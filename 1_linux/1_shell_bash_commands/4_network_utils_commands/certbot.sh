#install on ubuntu
apt install certbot -y

#install on centos
yum install letsencrypt -y

#one-liner command to get certs(nginx must be on, certbot place file to check in "webroot-path")
#centos
certbot certonly --agree-tos --email admin@example.com --webroot --webroot-path /usr/share/nginx/html -n -d app.example.com
#ubuntu
certbot certonly --agree-tos --email admin@example.com --webroot --webroot-path /var/www/html -n -d app.example.com
#fetch certs from dummy FQDN provided by nip.io
certbot certonly --agree-tos --email admin@example.com --webroot --webroot-path /var/www/html -n -d traefik.203.0.113.10.nip.io
#certs will be in: /etc/letsencrypt/live/
