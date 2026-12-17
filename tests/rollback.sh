#!/bin/bash
set -eu
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp ops/release.sh "$tmp"
cd "$tmp"
export PATH="$tmp:$PATH"
cat > helm <<'EOF'
#!/bin/bash
echo "$*" >> trace
if [[ $1 == list ]]; then echo "$HISTORY"; fi
EOF
cat > kubectl <<'EOF'
#!/bin/bash
echo "$*" >> trace
if [[ $* == *port-forward* ]]; then exit 1; fi
EOF
chmod +x helm kubectl
ln -s /bin/true minikube
ln -s /bin/true docker
for HISTORY in '[{"revision":"4"}]' '[]'; do
  export HISTORY
  : > trace
  if bash release.sh 2>/dev/null; then exit 1; fi
  if [[ $HISTORY == '[]' ]]; then grep -q 'scale deployment desk --replicas=0' trace
  else grep -q 'rollback desk 4' trace; fi
done
echo "Simulated rollback checks passed"
