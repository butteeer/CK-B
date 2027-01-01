#!/bin/bash
# Another project can use the module too

. "$(dirname "$0")/project.sh"
[ -d modules/site ] || fail "The module modules/site does not exist"
mkdir other && cp -r modules other/ && cd other || exit 1
cat > main.tf <<'EOF'
module "toys" {
  source = "./modules/site"
  name   = "toys"
  port   = 9001
}
module "games" {
  source = "./modules/site"
  name   = "games"
}
output "urls" { value = [module.toys.url, module.games.url] }
EOF
init
tofu apply -auto-approve -no-color > "$work/.log" 2>&1 || fail "The module does not work in another project: $(grep -m1 Error "$work/.log")"
[ "$(tofu output -json urls)" = '["http://toys.example:9001","http://games.example:8080"]' ] || fail "In another project, the output url gives $(tofu output -json urls)"
grep -qx port=9001 sites/toys.conf && grep -qx name=games sites/games.conf && grep -qx port=8080 sites/games.conf || fail "In another project, the files are not right"
[ "$(sort -u sites/*.conf | grep -c '^id=')" = 2 ] || fail "Both sites have the same ID"
tofu plan -no-color -var x=1 > /dev/null 2>&1
sed -i '/name   = "games"/d' main.tf
tofu validate -no-color > /dev/null 2>&1 && fail "The module works without a name"
exit 0
