#!/bin/sh

find content/apps -mindepth 1 -type d -exec sh -c '
    for dir do
        # Проверяем, есть ли в папке хотя бы один файл с "metainfo" в имени
        set -- "$dir"/*metainfo*
        if [ ! -e "$1" ]; then
            echo "$dir"
        fi
    done
' sh {} +
