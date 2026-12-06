#!/usr/bin/sh

mkdir -p "./content/apps/$TITLE"
TARGET_FILE="./content/apps/$TITLE/index.md"

cat <<'EOF' >"$TARGET_FILE"
+++
title = ""
description = ""
date = "YYYY-MM-DDThh:mm:ssZ"
authors = [""]

[taxonomies]
categories = [""]
tags = [""]
frameworks = [""]
architectures = ["x86_64", "arm64"]
license = [""]

[extra]
homepage = ""
repository = ""
bugtracker = ""
donations = ""
translations = ""
screenshots = ""
metadata = "https://github.com/appimage-sig/appimages/blob/main/content/apps/`$TITLE`/index.md"
install_x86_64 = ""
install_arm64 = ""
+++
EOF

echo "Файл создан $TARGET_FILE"
