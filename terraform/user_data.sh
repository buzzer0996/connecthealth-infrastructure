#!/bin/bash
# Bootstrap for the ConnectHealth lab web server (Amazon Linux 2023).
# Packages are downloaded over HTTPS, which the security group allows.
set -euo pipefail

dnf -y update --security
dnf -y install nginx

# Do not advertise the nginx version in responses or error pages.
cat > /etc/nginx/conf.d/00-hardening.conf <<'EOF'
server_tokens off;
add_header X-Content-Type-Options "nosniff" always;
add_header X-Frame-Options "DENY" always;
add_header Referrer-Policy "no-referrer" always;
EOF

cat > /usr/share/nginx/html/index.html <<'EOF'
<!doctype html>
<html lang="en">
<head><meta charset="utf-8"><title>ConnectHealth lab</title></head>
<body>
  <h1>ConnectHealth lab web server</h1>
  <p>Deployed by the Secure ConnectHealth Infrastructure project.</p>
  <p>Lab configuration: access is provided through AWS Systems Manager (SSM) port forwarding. The application uses HTTP locally and is for demonstration only. Do not use it for real or patient data.</p>
</body>
</html>
EOF

systemctl enable --now nginx
