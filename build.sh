#!/bin/sh


rm -fR  ./config
rm -fR  ./data

# Crear directorios de configuración
mkdir config
mkdir -p config/vmagent
mkdir -p config/vmalert/rules
mkdir -p config/alertmanager
mkdir -p config/vmauth

# Crear directorios de datos
mkdir data
mkdir -p data/victoria-metrics
mkdir -p data/vmagent
mkdir -p data/alertmanager
chown -R 65534:65534 data/alertmanager/
chmod -R 755 data/alertmanager/

mkdir -p data/victoria-logs
mkdir -p data/vmbackup
mkdir -p data/grafana/logs
mkdir -p data/grafana/data
mkdir -p data/grafana/plugins
mkdir -p data/grafana/provisioning
mkdir -p data/grafana/data/dashboards

# Dar permisos completos al directorio data/grafana/
chown -R 472:472 data/grafana/
chmod -R 755 data/grafana/
# Verificar permisos
ls -la data/grafana/
# Debería mostrar drwxr-xr-x con usuario 472



# 0. Configuración alertmanager
cat > config/alertmanager/alertmanager.yml << 'EOF'
# Configuración MÍNIMA de Alertmanager
route:
  receiver: 'null-receiver'

receivers:
  - name: 'null-receiver'
EOF

# 1. Configuración de vmagent
cat > config/vmagent/scrape.yml << 'EOF'
global:
  scrape_interval: 30s
  external_labels:
    cluster: 'single-node'
    environment: 'development'

scrape_configs:
  - job_name: 'victoriametrics'
    static_configs:
      - targets: ['victoria-metrics:8428']
    metrics_path: '/metrics'

  - job_name: 'vmagent'
    static_configs:
      - targets: ['vmagent:8429']

  - job_name: 'vmalert'
    static_configs:
      - targets: ['vmalert:8880']

  - job_name: 'alertmanager'
    static_configs:
      - targets: ['alertmanager:9093']

  - job_name: 'node-exporter'
    static_configs:
      - targets: ['host.docker.internal:9100']
    scrape_interval: 15s
EOF

# 2. Reglas de vmalert
cat > config/vmalert/rules/node-alerts.yml << 'EOF'
groups:
  - name: node-alerts
    rules:
      - alert: NodeDown
        expr: up == 0
        for: 1m
        labels:
          severity: critical
        annotations:
          summary: "Node {{ $labels.instance }} is down"
          description: "Instance {{ $labels.instance }} has been down for more than 1 minute"

      - alert: HighCPU
        expr: 100 - (avg by(instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100) > 80
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "High CPU usage on {{ $labels.instance }}"
          
      - alert: VictoriaMetricsDown
        expr: up{job="victoriametrics"} == 0
        for: 1m
        labels:
          severity: critical
        annotations:
          summary: "VictoriaMetrics is down"
          description: "VictoriaMetrics instance has been down for more than 1 minute"
EOF

# 3. Configuración de vmauth
cat > config/vmauth/auth.yml << 'EOF'
users:
  - username: "api-user"
    password: "secret-password"
    url_prefix: "http://victoria-metrics:8428"
EOF

# 4. Configuración de Grafana
cat > config/grafana/grafana.ini << 'EOF'
# Grafana configuration file
# https://grafana.com/docs/grafana/latest/setup-grafana/configure-grafana/

[server]
# Protocol (http, https, h2, socket)
protocol = http

# The ip address to bind to, empty will bind to all interfaces
http_addr =

# The http port to use
http_port = 3000

# The public facing domain name used to access grafana from a browser
domain = localhost

# Redirect to correct domain if host header does not match domain
enforce_domain = false

# Log level: debug, info, warn, error, critical
log_level = info

[database]
# You can configure the database connection by specifying type, host, name, user and password
# as separate properties or as on string using the url property.
type = sqlite3
path = grafana.db

[session]
provider = file
provider_config = sessions

[dataproxy]
logging = true
timeout = 30
keep_alive_seconds = 30

[analytics]
reporting_enabled = false
check_for_updates = false

[security]
admin_user = admin
admin_password = admin
secret_key = SW2YcwTIb9zpOOhoPsMm

# Disable gravatar profile images
disable_gravatar = true

# Content Security Policy
content_security_policy = false

[users]
# Disable user signup / registration
allow_sign_up = false

# Allow non admin users to create organizations
allow_org_create = false

# Set to true to automatically assign new users to the default organization (id 1)
auto_assign_org = true

# Set this value to automatically add new users to the provided org (if auto_assign_org above is set to true)
auto_assign_org_id = 1

# Default role new users will be automatically assigned (if auto_assign_org above is set to true)
auto_assign_org_role = Viewer

# Background text for the user field on the login page
login_hint = email or username

[auth]
# Login cookie name
login_cookie_name = grafana_session

# The lifetime (seconds) an authenticated user can be inactive before being required to login at next visit. Default is 7 days (604800).
login_maximum_inactive_lifetime_days = 7

# The maximum lifetime (seconds) an authenticated user can be logged in before being required to login. Default is 30 days (2592000).
login_maximum_lifetime_days = 30

# How often should auth tokens be rotated for authenticated users when being active. The default is each 10 minutes.
token_rotation_interval_minutes = 10

# Set to true to disable (hide) the login form, useful if you use OAuth
disable_login_form = false

[auth.anonymous]
# Enable anonymous access
enabled = false

# Organization name that should be used for unauthenticated users
org_name = Main Org.

# Role for unauthenticated users, other valid values are `Editor` and `Admin`
org_role = Viewer

# Hide the version number for unauthenticated users
hide_version = false

[panels]
# If set to true Grafana will allow script tags in text panels. Not recommended as it enable XSS vulnerabilities.
disable_sanitize_html = false

[plugins]
enable_alpha = false
app_tls_skip_verify_insecure = false

[feature_toggles]
# Enable features that are by default not available
enable =

[metrics]
# Enable metrics and HTTP endpoint (default = false)
enabled = true

# Disable total stats (stat_totals_*) metrics to be generated
disable_total_stats = false

# Graphite PREFIX parameter (default = grafana)
basic_auth_username =

# Graphite PREFIX parameter (default = grafana)
basic_auth_password =

# Metrics environment -  to add an addtional label to metrics
environment = production

# Send internal metrics to Graphite
interval_seconds = 10

[snapshots]
# External snapshot URL
external_enabled = true
external_snapshot_url = https://snapshots-origin.raintank.io
external_snapshot_name = Publish to snapshot.raintank.io

# Remove expired snapshot
snapshot_remove_expired = true

[dashboards]
# Number of dashboard versions to keep (per dashboard). Default: 20, Minimum: 1
versions_to_keep = 20

[log]
# Either "console", "file", "syslog". Default is console and file
mode = console

# Buffer length of channel. Keep it as 1000 unless you understand the logger code
buffer_len = 10000

# Either "debug", "info", "warn", "error", "critical", default is info
level = info

[log.console]
level = 

[log.file]
level = 

# This enables automated log rotate. 
log_rotate = true
max_lines = 1000000
max_lines_shift = 28
daily_rotate = true
max_days = 7

[log.syslog]
level = 

# Syslog facility. user, daemon, local0, local1, local2, local3, local4, local5, local6, local7
facility = 

# Syslog tag. By default, the process' argv[0] is used.
tag = 

[unified_alerting]
# This section configures Grafana's new unified alerting system (introduced in Grafana 8.0)
enabled = true

# This setting allows to set a custom interval for the alert rule evaluation.
min_interval = 10s

# This setting configures the max time to wait for the scheduler to send the alerts to the notifier.
max_attempts = 3

# This setting configures the evaluation timeout for the alert rule evaluation.
evaluation_timeout = 30s

[explore]
enabled = true

[graphite]
enabled = false

[istio]
enabled = false

[jaeger]
enabled = false

[temp_user]
enabled = false

[azure]
enabled = false

[google_analytics]
enabled = false

[rendering]
# Options to configure a custom HTTP server for image rendering
server_url =
callback_url =

[gravatar]
enabled = false

[quota]
enabled = false
EOF


# Crear configuración de dashboards para Grafana
echo "Creando config/grafana/provisioning/dashboards/dashboards.yml..."
cat << 'EOF' > config/grafana/provisioning/dashboards/dashboards.yml
apiVersion: 1

providers:
  - name: 'default'
    orgId: 1
    folder: ''
    type: file
    disableDeletion: false
    editable: true
    options:
      path: /var/lib/grafana/dashboards
EOF


# Verificar que los archivos existen
ls -la config/alertmanager/alertmanager.yml
ls -la config/vmagent/scrape.yml
ls -la config/vmalert/rules/node-alerts.yml
ls -la config/vmauth/auth.yml


#exit 1

# Iniciar todos los servicios
docker-compose up -d

# Verificar que están corriendo
docker-compose ps



exit 1

#Servicios disponibles ahora:
#
#    ✅ victoria-metrics: http://localhost:8428
#    ✅ vmagent: http://localhost:8429
#    ✅ vmalert: http://localhost:8880
#    ✅ alertmanager: http://localhost:9093
#    ✅ victoria-logs: http://localhost:9428
#    ✅ vmauth: http://localhost:8427
#    ✅ grafana: http://localhost:3000
