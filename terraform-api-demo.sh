#!/bin/bash

# Complete script for API-driven runs.

# 1. Define Variables

set -euo pipefail

if [ -z "$1" ] || [ -z "$2" ]; then
  echo "Usage: $0 <content_directory> <organization/workspace>"
  exit 1
fi

CONTENT_DIRECTORY="$1"
ORG_NAME="$(cut -d'/' -f1 <<<"$2")"
WORKSPACE_NAME="$(cut -d'/' -f2 <<<"$2")"

# 2. Create the File for Upload

UPLOAD_FILE_NAME="/tmp/my-api-tar-file.tar.gz"

tar -czvf "$UPLOAD_FILE_NAME" \
  --exclude='.terraform' \
  --exclude='.git' \
  --exclude='*.tfstate*' \
  -C "$CONTENT_DIRECTORY" .
  echo "Configuration archive created."

# 3. Look Up the Workspace ID

WORKSPACE_ID=($(curl \
  --header "Authorization: Bearer $TOKEN" \
  --header "Content-Type: application/vnd.api+json" \
  https://app.terraform.io/api/v2/organizations/$ORG_NAME/workspaces/$WORKSPACE_NAME \
  | jq -r '.data.id'))
  echo "Workspace ID: $WORKSPACE_ID"

# 4. Create a New Configuration Version

echo '{"data":{"type":"configuration-versions","attributes":{"auto-queue-runs":false}}}' > ./create_config_version.json

CONFIG_RESPONSE=$(curl \
  --header "Authorization: Bearer $TOKEN" \
  --header "Content-Type: application/vnd.api+json" \
  --request POST \
  --data @create_config_version.json \
  https://app.terraform.io/api/v2/workspaces/$WORKSPACE_ID/configuration-versions)

CONFIG_VERSION_ID=$(echo "$CONFIG_RESPONSE" | jq -r '.data.id')

UPLOAD_URL=$(echo "$CONFIG_RESPONSE" | jq -r '.data.attributes."upload-url" ')

echo "Configuration version created."

# 5. Upload the Configuration Content File

curl \
  --header "Content-Type: application/octet-stream" \
  --request PUT \
  --data-binary @"$UPLOAD_FILE_NAME" \
  $UPLOAD_URL

  echo "Configuration uploaded successfully."

# 6. Delete Temporary Files

# 6. Manually Create a Terraform Run

RUN_RESPONSE=$(curl \
  --header "Authorization: Bearer $TOKEN" \
  --header "Content-Type: application/vnd.api+json" \
  --request POST \
  --data "{
    \"data\": {
      \"type\": \"runs\",
      \"attributes\": {
        \"message\": \"Manual API-driven plan\",
        \"auto-apply\": false
      },
      \"relationships\": {
        \"workspace\": {
          \"data\": {
            \"type\": \"workspaces\",
            \"id\": \"$WORKSPACE_ID\"
          }
        },
        \"configuration-version\": {
          \"data\": {
            \"type\": \"configuration-versions\",
            \"id\": \"$CONFIG_VERSION_ID\"
          }
        }
      }
    }
  }" \
  https://app.terraform.io/api/v2/runs)

RUN_ID=$(echo "$RUN_RESPONSE" | jq -r '.data.id')

echo "Terraform run created: $RUN_ID"

# 7. Delete Temporary Files
rm -f "$UPLOAD_FILE_NAME"
rm ./create_config_version.json
