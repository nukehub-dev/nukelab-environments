#!/bin/bash
# SPDX-FileCopyrightText: 2023-2026 NukeHub Developers
# SPDX-License-Identifier: BSD-2-Clause

# Build environment images in dependency order.
#
# Images are discovered automatically from subdirectories containing a
# Dockerfile. Dependencies are read from ARG BASE_IMAGE in each Dockerfile.
# Images that depend on "conda-base" are treated as roots (conda-base is built
# elsewhere). Every other dependency must resolve to another discovered image.
#
# Usage: ./scripts/build.sh [image|all] [--no-cache] [--push] [--parallel]
#        ./scripts/build.sh --list
#        ./scripts/build.sh --affected

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
REGISTRY="${REGISTRY:-ghcr.io/nukehub-dev}"
BASE_TAG="${BASE_TAG:-latest}"
PARENT_TAG="${PARENT_TAG:-}"
STAGED_IMAGES="${STAGED_IMAGES:-}"
SHA_TAG="${SHA_TAG:-}"
TOOLCHAIN_VERSION="${TOOLCHAIN_VERSION:-$(git -C "$REPO_ROOT" describe --tags --always --dirty 2>/dev/null || echo dev)}"
NO_CACHE=""
PUSH=""
PARALLEL=""

if [ -n "${CONTAINER_ENGINE:-}" ]; then
	ENGINE="$CONTAINER_ENGINE"
elif command -v docker >/dev/null 2>&1; then
	ENGINE="docker"
elif command -v podman >/dev/null 2>&1; then
	ENGINE="podman"
else
	echo "No container engine found (tried docker, podman)" >&2
	exit 1
fi

# Use buildx when requested (required for advanced cache backends such as
# type=gha or type=registry). Podman does not provide buildx, so this is opt-in.
if [ "${USE_BUILDX:-}" = "1" ] && [ "$ENGINE" = "docker" ] && docker buildx version >/dev/null 2>&1; then
	BUILD_SUBCMD=("buildx" "build")
else
	BUILD_SUBCMD=("build")
fi

# Optional BuildKit cache backend imports/exports (e.g. type=gha, type=registry).
# CACHE_FROM / CACHE_TO are treated as prefixes; the image name is appended to
# the scope so each image gets its own cache key.
CACHE_FROM_PREFIX="${CACHE_FROM:-}"
CACHE_TO_PREFIX="${CACHE_TO:-}"

usage() {
	cat <<EOF
Usage: $(basename "$0") [image|all] [--no-cache] [--push] [--parallel]
       $(basename "$0") --list
       $(basename "$0") --affected

Images:
  all                 Build all images in dependency order
  <image>             Build a single image (parent must already exist)

Options:
  --list              Print discovered images in dependency order
  --affected          Print changed images and their descendants from stdin
                      (one repository-relative path per line)
  --no-cache          Disable the layer cache
  --push              Push images after building
  --parallel          Build independent images within each dependency level
                      in parallel (default is sequential)

Environment variables:
  REGISTRY            Image registry prefix (default: ghcr.io/nukehub-dev)
  BASE_TAG            Primary target tag for images and staged in-repo parents
                      (default: latest)
  PARENT_TAG          Tag for published parents outside this repo
                      (default: BASE_TAG)
  STAGED_IMAGES       Space-separated in-repo parents already pushed under
                      BASE_TAG in this run
  SHA_TAG             Optional additional tag, e.g. sha-abcdef1
  TOOLCHAIN_VERSION   Version recorded in toolchain manifests
                      (default: git describe, or "dev" outside a git checkout)
  CONTAINER_ENGINE    Force docker or podman
  USE_BUILDX          When set to 1 and engine is docker, use "docker buildx build"
                      (required for advanced cache backends such as type=gha)
  CACHE_FROM          BuildKit cache import prefix, e.g. type=gha,scope=foo
                      (image name is appended to the scope)
  CACHE_TO            BuildKit cache export prefix, e.g. type=gha,mode=max,scope=foo
                      (image name is appended to the scope)
EOF
}

# Collect image directories in deterministic order.
discover_images() {
	mapfile -t DOCKERFILES < <(find "$REPO_ROOT" -maxdepth 2 -name Dockerfile \
		-not -path "$REPO_ROOT/scripts/*" \
		-not -path "$REPO_ROOT/.github/*" |
		sort)
	for dockerfile in "${DOCKERFILES[@]}"; do
		basename "$(dirname "$dockerfile")"
	done
}

# Return the in-repo parent image name from ARG BASE_IMAGE, or empty.
parent_of() {
	local image=$1
	local dockerfile="$REPO_ROOT/$image/Dockerfile"
	local base_image
	base_image=$(grep -E '^ARG BASE_IMAGE=' "$dockerfile" 2>/dev/null | head -1 | cut -d= -f2- || true)
	if [ -z "$base_image" ]; then
		echo ""
		return
	fi
	base_image=${base_image//\"/}
	base_image=${base_image//\'/}
	printf '%s' "$base_image" | sed -E 's|^.*/([^/:]+):.*$|\1|'
}

# Topologically sort discovered images by dependency depth.
# Prints "<level> <image>" per line, sorted by level then image name.
# Parents that are not discovered in this repository (e.g. base images built
# elsewhere) are treated as external roots with depth 0.
sort_images() {
	local -a all_images
	local -A parents
	local -A depth
	local -A discovered

	mapfile -t all_images < <(discover_images)

	if [ ${#all_images[@]} -eq 0 ]; then
		echo "No Dockerfiles found" >&2
		exit 1
	fi

	for image in "${all_images[@]}"; do
		discovered["$image"]=1
		parents["$image"]=$(parent_of "$image")
		depth["$image"]=0
	done

	# Iteratively propagate depths until stable. Skip parents that are not
	# discovered locally; they are external images and this repo cannot build
	# them, so treat them as roots.
	local changed=1
	while [ "$changed" -eq 1 ]; do
		changed=0
		for image in "${all_images[@]}"; do
			parent="${parents[$image]:-}"
			if [ -n "$parent" ] && [ -n "${discovered[$parent]:-}" ]; then
				new_depth=$((depth[$parent] + 1))
				if [ "$new_depth" -gt "${depth[$image]}" ]; then
					depth["$image"]=$new_depth
					changed=1
				fi
			fi
		done
	done

	# Print images sorted by depth, then alphabetically.
	for image in "${all_images[@]}"; do
		echo "${depth[$image]} $image"
	done | sort -k1,1n -k2,2
}

# Print changed images and their descendants from stdin paths, in dependency
# order. Only changes under a directory containing a Dockerfile affect images.
affected_images() {
	local -a all_images
	local -A discovered=()
	local -A parents=()
	local -A affected=()

	mapfile -t all_images < <(discover_images)
	for image in "${all_images[@]}"; do
		discovered["$image"]=1
		parents["$image"]=$(parent_of "$image")
	done

	local path dir
	while IFS= read -r path; do
		path=${path#./}
		dir=${path%%/*}
		if [ -n "$dir" ] && [ -n "${discovered[$dir]:-}" ]; then
			affected["$dir"]=1
		fi
	done

	local changed=1
	while [ "$changed" -eq 1 ]; do
		changed=0
		for image in "${all_images[@]}"; do
			[ -n "${affected[$image]:-}" ] && continue
			parent="${parents[$image]:-}"
			if [ -n "$parent" ] && [ -n "${affected[$parent]:-}" ]; then
				affected["$image"]=1
				changed=1
			fi
		done
	done

	local line image
	while IFS= read -r line; do
		read -r _ image <<<"$line"
		if [ -n "${affected[$image]:-}" ]; then
			echo "$image"
		fi
	done < <(sort_images)
}

# Return 0 when the image has already been pushed under BASE_TAG in this run.
image_was_staged() {
	local candidate=$1
	local image
	local -a staged=()
	read -r -a staged <<<"$STAGED_IMAGES"
	for image in "${staged[@]}"; do
		if [ "$image" = "$candidate" ]; then
			return 0
		fi
	done
	return 1
}

# Return all tags for an image as separate -t arguments.
image_tags() {
	local name=$1
	printf ' -t %s/%s:%s' "$REGISTRY" "$name" "$BASE_TAG"
	if [ -n "$SHA_TAG" ]; then
		printf ' -t %s/%s:%s' "$REGISTRY" "$name" "$SHA_TAG"
	fi
}

# Push all tags for an image.
push_image() {
	local name=$1
	local tag="${REGISTRY}/${name}:${BASE_TAG}"
	echo "==> Pushing ${tag}"
	$ENGINE push "${tag}"
	if [ -n "$SHA_TAG" ]; then
		local sha_tag="${REGISTRY}/${name}:${SHA_TAG}"
		echo "==> Pushing ${sha_tag}"
		$ENGINE push "${sha_tag}"
	fi
}

build_image() {
	local name=$1
	local tag_args
	tag_args=$(image_tags "$name")
	echo "==> Building ${REGISTRY}/${name} from ${name}/Dockerfile"

	local parent parent_tag="${PARENT_TAG:-$BASE_TAG}"
	parent=$(parent_of "$name")
	if [ -n "$parent" ] && [ -f "$REPO_ROOT/$parent/Dockerfile" ] && image_was_staged "$parent"; then
		parent_tag="$BASE_TAG"
	fi

	local cache_args=""
	if [ -n "$CACHE_FROM_PREFIX" ]; then
		cache_args="${cache_args} --cache-from ${CACHE_FROM_PREFIX}-${name}"
	fi
	if [ -n "$CACHE_TO_PREFIX" ]; then
		cache_args="${cache_args} --cache-to ${CACHE_TO_PREFIX}-${name}"
	fi

	# The docker-container buildx driver pushes directly to the registry when
	# requested, avoiding a duplicate --load copy in the local daemon.
	# Without buildx, or without --push, load locally as usual.
	local load_arg="" push_arg=""
	if [ "${#BUILD_SUBCMD[@]}" -gt 1 ]; then
		if [ -n "$PUSH" ]; then
			push_arg="--push"
		else
			load_arg="--load"
		fi
	fi

	# shellcheck disable=SC2086
	"$ENGINE" "${BUILD_SUBCMD[@]}" \
		${NO_CACHE} \
		--build-arg REGISTRY="${REGISTRY}" \
		--build-arg BASE_TAG="${parent_tag}" \
		--build-arg TOOLCHAIN_VERSION="${TOOLCHAIN_VERSION}" \
		${tag_args} \
		${cache_args} \
		${load_arg} \
		${push_arg} \
		-f "${REPO_ROOT}/${name}/Dockerfile" \
		"${REPO_ROOT}/${name}"
	if [ -n "$PUSH" ] && [ "${#BUILD_SUBCMD[@]}" -eq 1 ]; then
		push_image "$name"
	fi
}

# Build a single level of images. If --parallel is set, run builds in the
# background and wait for completion before returning.
build_level() {
	local -a level_images=("$@")
	if [ ${#level_images[@]} -eq 0 ]; then
		return
	fi

	if [ -n "$PARALLEL" ]; then
		local -a pids=()
		for image in "${level_images[@]}"; do
			build_image "$image" &
			pids+=("$!")
		done
		local failed=0
		for pid in "${pids[@]}"; do
			if ! wait "$pid"; then
				failed=1
			fi
		done
		if [ "$failed" -eq 1 ]; then
			exit 1
		fi
	else
		for image in "${level_images[@]}"; do
			build_image "$image"
		done
	fi
}

main() {
	local target="${1:-all}"

	if [[ "$target" == "--help" || "$target" == "-h" ]]; then
		usage
		exit 0
	fi
	if [[ "$target" == "--list" ]]; then
		sort_images | awk '{print $2}'
		exit 0
	fi
	if [[ "$target" == "--affected" ]]; then
		affected_images
		exit 0
	fi

	shift || true
	while [[ $# -gt 0 ]]; do
		case "$1" in
		--no-cache) NO_CACHE="--no-cache" ;;
		--push) PUSH="1" ;;
		--parallel) PARALLEL="1" ;;
		--help | -h)
			usage
			exit 0
			;;
		*)
			echo "Unknown option: $1"
			usage
			exit 1
			;;
		esac
		shift
	done

	case "$target" in
	all)
		local sort_images_output
		sort_images_output=$(sort_images) || exit 1
		mapfile -t build_order <<<"$sort_images_output"

		if [ ${#build_order[@]} -eq 0 ]; then
			echo "No images to build" >&2
			exit 1
		fi

		echo "==> Build plan:"
		local plan_level=""
		local plan_image=""
		for line in "${build_order[@]}"; do
			read -r plan_level plan_image <<<"$line"
			echo "    level $plan_level: $plan_image"
		done

		# Group by dependency level so --parallel can run independent images
		# within a level at the same time.
		local batch_level=-1
		local -a batch_images=()
		local img_level=""
		local img_name=""
		for line in "${build_order[@]}"; do
			read -r img_level img_name <<<"$line"
			if [ "$img_level" -ne "$batch_level" ] && [ "$batch_level" -ne -1 ]; then
				echo "==> Building level $batch_level (${#batch_images[@]} image(s)): ${batch_images[*]}"
				build_level "${batch_images[@]}"
				batch_images=()
			fi
			batch_level=$img_level
			batch_images+=("$img_name")
		done
		if [ ${#batch_images[@]} -gt 0 ]; then
			echo "==> Building level $batch_level (${#batch_images[@]} image(s)): ${batch_images[*]}"
			build_level "${batch_images[@]}"
		fi
		;;
	*)
		# Validate the requested image exists.
		if [ ! -f "${REPO_ROOT}/${target}/Dockerfile" ]; then
			echo "Unknown image: $target" >&2
			usage >&2
			exit 1
		fi
		build_image "$target"
		;;
	esac

	echo "==> Build complete"
}

main "$@"
