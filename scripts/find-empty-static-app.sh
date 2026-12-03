#!/bin/bash
# Outputs a JSON array of static web apps that have no linked repository and
# have never been deployed to (default environment status WaitingForDeployment).
set -euo pipefail

SUBSCRIPTIONS=(
    "a8140a9e-f1b0-481f-a4de-09e2ee23f7ab:sds-platform-shutter-webapp-sbox-rg"
    "b72ab7b7-723f-4b18-b6f6-03b0f2c6a1bb:cft-platform-shutter-webapp-sbox-rg"
    "5ca62022-6aa2-4cee-aaa7-e7536c8d566c:sds-platform-shutter-webapp-prod-rg"
    "8cbc6f36-7c56-4963-9d36-739db5d00b27:cft-platform-shutter-webapp-prod-rg"
    "ed302caf-ec27-4c64-a05e-85731c3ce90e:MTA-STS-Site"
)

APPS_JSON="[]"

for SUBSCRIPTION_PAIR in "${SUBSCRIPTIONS[@]}"; do
    IFS=":" read -r SUBSCRIPTION RESOURCE_GROUP <<< "$SUBSCRIPTION_PAIR"
    echo "========================================" >&2
    echo "Processing resource group: $RESOURCE_GROUP in subscription: $SUBSCRIPTION" >&2

    STATIC_WEB_APPS=$(az staticwebapp list --subscription "$SUBSCRIPTION" --resource-group "$RESOURCE_GROUP" --query "[].name" -o tsv)

    for APP in $STATIC_WEB_APPS; do
        RepositoryUrl=$(az staticwebapp show --subscription "$SUBSCRIPTION" -n "$APP" -g "$RESOURCE_GROUP" --query repositoryUrl -o tsv)
        if [ -n "$RepositoryUrl" ]; then
            continue
        fi

        STATUS=$(az staticwebapp environment list --subscription "$SUBSCRIPTION" -n "$APP" -g "$RESOURCE_GROUP" --query "[?name=='default'].status | [0]" -o tsv)
        echo "Static web app: $APP has no repository URL, default environment status: $STATUS" >&2
        if [ "$STATUS" = "WaitingForDeployment" ]; then
            echo "Queuing default shutter page deployment for: $APP" >&2
            APPS_JSON=$(jq -c --arg n "$APP" --arg g "$RESOURCE_GROUP" --arg s "$SUBSCRIPTION" \
                '. + [{name: $n, resource_group: $g, subscription: $s}]' <<< "$APPS_JSON")
        fi
    done
done

echo "$APPS_JSON"
