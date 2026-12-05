#!/usr/bin/env bash
# Prints the DNS records Firebase Hosting wants for every reckip.com domain, and their status.
# Run in Cloud Shell as a project owner. Add them in Cloudflare as "DNS only" (grey cloud).
T=$(gcloud auth print-access-token)
H=https://firebasehosting.googleapis.com/v1beta1
for x in "spend-prod reckip-spend-prod spend.reckip.com" "pass-prod reckip-pass-prod pass.reckip.com" \
         "vault-prod reckip-vault-prod vault.reckip.com" "spend-prod reckip reckip.com" "spend-prod reckip www.reckip.com"; do
  set -- $x; PRJ=reckip-$1
  curl -s -H "Authorization: Bearer $T" -H "x-goog-user-project: $PRJ" "$H/projects/$PRJ/sites/$2/customDomains/$3" |
    jq -r --arg d "$3" '"## \($d) host=\(.hostState) own=\(.ownershipState) cert=\(.cert.state)",
      ((.requiredDnsUpdates.desired // [])[] | .domainName as $n | .records[] | "\($n) \(.type) \(.rdata) [\(.requiredAction)]")'
done
