#!/usr/bin/env bash
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive
# Use the Docker Desktop proxy for Ubuntu's signed indexes on this host.
printf 'deb http://archive.ubuntu.com/ubuntu jammy main\n' > /etc/apt/sources.list
cat > /etc/apt/apt.conf.d/80practice5-proxy <<'EOF'
Acquire::http::Proxy "http://http.docker.internal:3128";
Acquire::http::Proxy::practice5-nexus "DIRECT";
Acquire::Retries "2";
Acquire::http::Timeout "35";
EOF
apt-get -o APT::Update::Error-Mode=any update
install -d -m 0755 /etc/apt/keyrings
install -m 0644 /src/nexus/syspulse.gpg /etc/apt/keyrings/syspulse.gpg
origin=http://practice5-nexus:8081/repository/syspulse
install -m 0600 /dev/null /etc/apt/auth.conf.d/syspulse.conf
printf 'machine http://practice5-nexus:8081/repository/syspulse login %s password %s\n' \
    "$NEXUS_USER" "$NEXUS_PASSWORD" > /etc/apt/auth.conf.d/syspulse.conf
printf 'deb [arch=amd64 signed-by=/etc/apt/keyrings/syspulse.gpg] %s stable main\n' "$origin" \
    > /etc/apt/sources.list.d/syspulse.list
cat /etc/apt/sources.list.d/syspulse.list
apt-get -o APT::Update::Error-Mode=any update
apt-cache policy syspulse
grep -Fq "$origin stable/main amd64 Packages" < <(apt-cache policy syspulse)
version=$(cat /src/dist/version.txt)
[[ $(apt-cache policy syspulse | sed -n 's/^  Candidate: //p') == "$version" ]]
apt-get --print-uris -y install "syspulse=$version" | grep -F "'$origin/"
apt-get install -y "syspulse=$version"
dpkg -s syspulse
[[ $(dpkg-query -W -f='${Version}' syspulse) == "$version" ]]
[[ $(syspulse --version) == "syspulse $version" ]]
syspulse --version
syspulse
