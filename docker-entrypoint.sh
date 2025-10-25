#!/bin/sh
set -e

# Generate nginx config based on ACTIVE_POOL
echo "Generating Nginx config with ACTIVE_POOL=${ACTIVE_POOL}"

if [ "${ACTIVE_POOL}" = "green" ]; then
    # Green is primary, Blue is backup
    cat > /etc/nginx/nginx.conf <<EOF
events {
    worker_connections 1024;
}

http {
    access_log /var/log/nginx/access.log;
    error_log /var/log/nginx/error.log warn;

    upstream app_backend {
        server app_green:${APP_PORT} max_fails=1 fail_timeout=3s;
        server app_blue:${APP_PORT} max_fails=1 fail_timeout=3s backup;
    }

    server {
        listen 80;
        server_name localhost;

        proxy_connect_timeout 2s;
        proxy_send_timeout 3s;
        proxy_read_timeout 3s;
        
        proxy_next_upstream error timeout http_500 http_502 http_503 http_504;
        proxy_next_upstream_tries 2;
        proxy_next_upstream_timeout 5s;

        location / {
            proxy_pass http://app_backend;
            proxy_http_version 1.1;
            
            proxy_set_header Host \$host;
            proxy_set_header X-Real-IP \$remote_addr;
            proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto \$scheme;
            
            proxy_buffering off;
        }

        location /nginx-health {
            access_log off;
            return 200 "healthy\n";
            add_header Content-Type text/plain;
        }
    }
}
EOF
else
    # Blue is primary (default), Green is backup
    cat > /etc/nginx/nginx.conf <<EOF
events {
    worker_connections 1024;
}

http {
    access_log /var/log/nginx/access.log;
    error_log /var/log/nginx/error.log warn;

    upstream app_backend {
        server app_blue:${APP_PORT} max_fails=1 fail_timeout=3s;
        server app_green:${APP_PORT} max_fails=1 fail_timeout=3s backup;
    }

    server {
        listen 80;
        server_name localhost;

        proxy_connect_timeout 2s;
        proxy_send_timeout 3s;
        proxy_read_timeout 3s;
        
        proxy_next_upstream error timeout http_500 http_502 http_503 http_504;
        proxy_next_upstream_tries 2;
        proxy_next_upstream_timeout 5s;

        location / {
            proxy_pass http://app_backend;
            proxy_http_version 1.1;
            
            proxy_set_header Host \$host;
            proxy_set_header X-Real-IP \$remote_addr;
            proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto \$scheme;
            
            proxy_buffering off;
        }

        location /nginx-health {
            access_log off;
            return 200 "healthy\n";
            add_header Content-Type text/plain;
        }
    }
}
EOF
fi

echo "Nginx config generated successfully"
cat /etc/nginx/nginx.conf

# Start nginx
exec nginx -g 'daemon off;'

