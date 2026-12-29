#!/bin/bash
set -e

EXTRA_DOMAIN="kube-system.svc.cluster.local"

# Check if test pod has its own DNS settings
DNS_CONFIG=$(kubectl get pod dns-test -n dns-debug -o jsonpath='{.spec.dnsConfig}')
if [[ -z "$DNS_CONFIG" ]]; then
    echo "Pod dns-test does not have custom DNS configuration"
    exit 1
fi

# Check if pod has correct DNS policy
DNS_POLICY=$(kubectl get pod dns-test -n dns-debug -o jsonpath='{.spec.dnsPolicy}')
if [[ "$DNS_POLICY" != "None" ]] && [[ "$DNS_POLICY" != "ClusterFirst" ]]; then
    echo "Incorrect DNS policy. Expected None or ClusterFirst, got $DNS_POLICY"
    exit 1
fi

# Check if search domains are configured
SEARCH_DOMAINS=$(kubectl get pod dns-test -n dns-debug -o jsonpath='{.spec.dnsConfig.searches[*]}')
if [[ -z "$SEARCH_DOMAINS" ]]; then
    echo "No search domains configured in pod's DNS config"
    exit 1
fi
if [[ " $SEARCH_DOMAINS " != *" $EXTRA_DOMAIN "* ]]; then
    echo "Pod dns-test does not search $EXTRA_DOMAIN. Configured: $SEARCH_DOMAINS"
    exit 1
fi

echo "DNS configuration validation successful"
exit 0 