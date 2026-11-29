#!/bin/sh

set -ux

CONTENT_DIR="content/apps"
GITHUB_TOKEN="${GITHUB_TOKEN:-}"

sed_in_place() {
    if sed --version >/dev/null 2>&1; then
        sed -i "$@"
    else
        sed -i '' "$@"
    fi
}

fetch_release_assets() {
    url="$1"
    resp_file=$(mktemp)

    if [ -n "$GITHUB_TOKEN" ]; then
        status=$(curl -s -H "Accept: application/vnd.github.v3+json" -H "Authorization: token ${GITHUB_TOKEN}" -o "$resp_file" -w '%{http_code}' "$url")
    else
        status=$(curl -s -H "Accept: application/vnd.github.v3+json" -o "$resp_file" -w '%{http_code}' "$url")
    fi

    body=$(cat "$resp_file")
    rm -f "$resp_file"

    if [ "$status" -eq 404 ]; then
        echo "404"
        return 1
    fi
    if [ "$status" -ge 400 ]; then
        if printf '%s' "$body" | grep -qi "API rate limit exceeded"; then
            echo "rate_limit"
            return 1
        fi
        echo "api_error"
        return 1
    fi

    tag=$(printf '%s' "$body" | jq -r '.tag_name // empty' 2>/dev/null)
    if [ -z "$tag" ]; then
        echo "no_release"
        return 1
    fi

    assets=$(printf '%s' "$body" | jq -r '.assets[] | select(.browser_download_url | endswith(".AppImage")) | "\(.browser_download_url)|\(.updated_at)"' 2>/dev/null | sed '/^$/d')
    if [ -z "$assets" ]; then
        echo "no_asset"
        return 1
    fi

    printf '%s\n' "$assets"
    return 0
}

get_all_github_assets() {
    repo_owner="$1"
    repo_name="$2"
    base_url="https://api.github.com/repos/${repo_owner}/${repo_name}/releases"
    combined_assets=""

    latest_res=$(fetch_release_assets "${base_url}/latest")
    latest_status=$?
    if [ $latest_status -eq 0 ]; then
        combined_assets="$latest_res"
    elif [ "$latest_res" = "rate_limit" ]; then
        echo "rate_limit"
        return 1
    fi

    cont_res=$(fetch_release_assets "${base_url}/tags/continuous")
    cont_status=$?
    if [ $cont_status -eq 0 ]; then
        if [ -n "$combined_assets" ]; then
            combined_assets=$(printf '%s\n%s' "$combined_assets" "$cont_res")
        else
            combined_assets="$cont_res"
        fi
    elif [ "$cont_res" = "rate_limit" ]; then
        echo "rate_limit"
        return 1
    fi

    if [ -n "$combined_assets" ]; then
        printf '%s\n' "$combined_assets" | sort -t'|' -k2 -r | awk -F'|' '!seen[$1]++'
        return 0
    fi

    if [ "$latest_res" = "404" ] && [ "$cont_res" = "404" ]; then
        echo "404"
    elif [ "$latest_res" = "no_asset" ] || [ "$cont_res" = "no_asset" ]; then
        echo "no_asset"
    elif [ "$latest_res" = "no_release" ] || [ "$cont_res" = "no_release" ]; then
        echo "no_release"
    else
        echo "api_error"
    fi
    return 1
}

parse_github_url() {
    url_stripped=$(printf '%s' "$1" | sed 's/[[:space:]>)]*$//')
    clean_url=$(printf '%s' "$url_stripped" | sed -E 's|^https?://(www\.)?github\.com/||I')
    clean_url=$(printf '%s' "$clean_url" | sed -E 's|^github\.com/||I')
    clean_url=$(printf '%s' "$clean_url" | sed -E 's/\.git$//; s|/.*$||2')

    owner=$(printf '%s' "$clean_url" | cut -d'/' -f1)
    repo=$(printf '%s' "$clean_url" | cut -d'/' -f2)

    if [ -z "$repo" ]; then
        clean_url2=$(printf '%s' "$url_stripped" | sed -E 's|^https?://(www\.)?github\.com/||I; s/\.git$//;')
        owner=$(printf '%s' "$clean_url2" | cut -d'/' -f1)
        repo=$(printf '%s' "$clean_url2" | cut -d'/' -f2)
    fi

    if [ -z "$owner" ] || [ -z "$repo" ]; then
        return 1
    fi

    printf '%s/%s' "$owner" "$repo"
    return 0
}

escape_sed() {
    printf '%s' "$1" | sed 's/[\\|&]/\\&/g'
}

match_architecture() {
    field_arch="$1"
    old_url="$2"
    all_new_assets="$3"
    arch="default"

    hint="${field_arch} ${old_url}"

    if printf '%s' "$hint" | grep -qiE "(arm64|aarch64)"; then
        arch="arm64"
    elif printf '%s' "$hint" | grep -qiE "(armv7l|armhf)"; then
        arch="armv7l"
    elif printf '%s' "$hint" | grep -qiE "(x86_64|x64|amd64)"; then
        arch="x86_64"
    elif printf '%s' "$hint" | grep -qiE "(i686|i386|x86)"; then
        arch="x86"
    elif printf '%s' "$hint" | grep -qiE "(riscv64)"; then
        arch="riscv64"
    elif printf '%s' "$hint" | grep -qiE "(ppc64le)"; then
        arch="ppc64le"
    fi

    all_new_urls=$(printf '%s\n' "$all_new_assets" | cut -d'|' -f1)

    case "$arch" in
    arm64)
        printf '%s\n' "$all_new_urls" | grep -iE "(arm64|aarch64)" | head -1
        return 0
        ;;
    armv7l)
        printf '%s\n' "$all_new_urls" | grep -iE "(armv7l|armhf)" | head -1
        return 0
        ;;
    riscv64)
        printf '%s\n' "$all_new_urls" | grep -iE "riscv64" | head -1
        return 0
        ;;
    ppc64le)
        printf '%s\n' "$all_new_urls" | grep -iE "ppc64le" | head -1
        return 0
        ;;
    x86_64)
        printf '%s\n' "$all_new_urls" | grep -vE "(arm64|aarch64|armv7l|armhf)" | grep -iE "(x86_64|x64|amd64)" | head -1
        return 0
        ;;
    x86)
        printf '%s\n' "$all_new_urls" | grep -iE "(i686|i386)" | head -1
        return 0
        ;;
    esac

    printf '%s\n' "$all_new_urls" | head -1
    return 0
}

main() {
    if [ ! -d "$CONTENT_DIR" ]; then
        echo "✗ Папка $CONTENT_DIR не найдена"
        exit 1
    fi

    updated_count=0
    skipped_count=0
    error_count=0

    for app_dir in "$CONTENT_DIR"/*; do
        if [ ! -d "$app_dir" ]; then
            continue
        fi

        app_name=$(basename "$app_dir")
        index_file="${app_dir}/index.md"

        if [ ! -f "$index_file" ]; then
            skipped_count=$((skipped_count + 1))
            continue
        fi

        # Находим все строки вида: install_<arch> = "..."
        install_entries=$(sed -nE 's/^[[:space:]]*(install_[a-zA-Z0-9_]+)[[:space:]]*=[[:space:]]*"([^"]*)".*/\1|\2/p' "$index_file")

        if [ -z "$install_entries" ]; then
            skipped_count=$((skipped_count + 1))
            continue
        fi

        # Ищем репозиторий GitHub сначала в значениях install_$arch, затем в остальном файле
        github_repo=$(printf '%s\n' "$install_entries" | cut -d'|' -f2 | grep -E 'https?://(www\.)?github\.com/' | head -n 1)

        if [ -z "$github_repo" ]; then
            github_repo=$(grep -oE 'https?://(www\.)?github\.com/[^/[:space:]>)]+/[^/[:space:]>)]+' "$index_file" | head -n 1)
        fi

        if [ -z "$github_repo" ]; then
            skipped_count=$((skipped_count + 1))
            continue
        fi

        if ! repo_info=$(parse_github_url "$github_repo") || [ -z "$repo_info" ]; then
            echo "✗ $app_name: не удалось распарсить URL: $github_repo"
            error_count=$((error_count + 1))
            continue
        fi

        repo_owner=$(printf '%s' "$repo_info" | cut -d'/' -f1)
        repo_name=$(printf '%s' "$repo_info" | cut -d'/' -f2)

        all_assets=$(get_all_github_assets "$repo_owner" "$repo_name")
        asset_status=$?

        if [ $asset_status -ne 0 ]; then
            if [ "$all_assets" = "no_release" ] || [ "$all_assets" = "no_asset" ]; then
                skipped_count=$((skipped_count + 1))
            elif [ "$all_assets" = "404" ]; then
                echo "✗ $app_name: репозиторий не найден ($repo_info)"
                error_count=$((error_count + 1))
            elif [ "$all_assets" = "rate_limit" ]; then
                echo "✗ Превышен лимит запросов GitHub API."
                error_count=$((error_count + 1))
            else
                echo "✗ $app_name: ошибка при вызове API ($all_assets)"
                error_count=$((error_count + 1))
            fi
            continue
        fi

        is_file_updated=0
        current_file_date=$(grep -E '^[[:space:]]*date[[:space:]]*=[[:space:]]*"[^"]+"' "$index_file" | head -n 1 | cut -d'"' -f2)

        for entry in $install_entries; do
            [ -z "$entry" ] && continue

            field_name=$(printf '%s' "$entry" | cut -d'|' -f1)
            old_url=$(printf '%s' "$entry" | cut -d'|' -f2)
            field_arch="${field_name#install_}"

            new_url=$(match_architecture "$field_arch" "$old_url" "$all_assets")
            if [ -z "$new_url" ]; then
                continue
            fi

            asset_datetime=$(printf '%s\n' "$all_assets" | grep -F "$new_url" | cut -d'|' -f2 | head -n 1)
            need_date_update=0
            if [ -n "$asset_datetime" ] && [ -n "$current_file_date" ] && [ "$current_file_date" != "$asset_datetime" ]; then
                need_date_update=1
            fi

            if [ "$old_url" = "$new_url" ] && [ $need_date_update -eq 0 ]; then
                continue
            fi

            if [ "$old_url" != "$new_url" ]; then
                new_escaped=$(escape_sed "$new_url")
                sed_in_place -E "s|^([[:space:]]*${field_name}[[:space:]]*=[[:space:]]*\")[^\"]*(\".*)|\1${new_escaped}\2|" "$index_file"
                is_file_updated=1
            fi

            if [ $need_date_update -eq 1 ]; then
                sed_in_place -E "s|^([[:space:]]*date[[:space:]]*=[[:space:]]*\")[^\"]*(\".*)|\1${asset_datetime}\2|" "$index_file"
                is_file_updated=1
                current_file_date="$asset_datetime"
            fi
        done

        if [ $is_file_updated -eq 1 ]; then
            echo "✓ $app_name: данные обновлены (ссылки или дата релиза)"
            updated_count=$((updated_count + 1))
        else
            skipped_count=$((skipped_count + 1))
        fi
    done

    echo ""
    echo "=== Итоги ==="
    echo "Обновлено файлов: $updated_count"
    echo "Пропущено/Актуально: $skipped_count"
    echo "Ошибок: $error_count"
}

main "$@"
