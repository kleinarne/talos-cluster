{{/* Define the secrets */}}
{{- define "forgejo.secrets" -}}

{{ $DOMAIN := .Values.config.nodeIP | quote -}}
{{ $URL := (printf "http://%s:%v/" .Values.config.nodeIP .Values.service.main.ports.main.port) }}
{{- if and (.Values.route.main.enabled) (gt (len .Values.route.main.hostnames) 0) -}}
  {{- $DOMAIN = (index .Values.route.main.hostnames 0) -}}
  {{- $URL = (printf "https://%s/" (index .Values.route.main.hostnames 0)) -}}
{{- end -}}
{{- if .Values.ingress.main.enabled -}}
  {{- $DOMAIN = (index .Values.ingress.main.hosts 0).host -}}
  {{- $URL = (printf "https://%s/" (index .Values.ingress.main.hosts 0).host) -}}
{{- end -}}
{{- $pgHost := (.Values.dependencies.postgresql.depconfig.creds.plainhost | trimAll "\"") -}}

secret:
  enabled: true
  data:
    app.ini: |-
      APP_NAME = {{ .Values.config.APP_NAME }}
      RUN_MODE = {{ .Values.config.RUN_MODE }}

      [cache]
      {{- if .Values.dependencies.memcached.enabled }}
      ADAPTER = memcache
      ENABLED = true
      HOST = {{ printf "%v-memcached-main:11211" (include "tc.v1.common.lib.chart.names.fullname" $) }}
      {{- else }}
      ADAPTER = memory
      ENABLED = true
      HOST =
      {{- end }}
      {{- range $catindex, $catvalue := .Values.customConfig }}
      {{- if eq $catvalue.name "cache" }}
      {{- range $index, $value := $catvalue.keys }}
      {{ $value.name }} = {{ $value.value }}
      {{- end }}
      {{- end }}
      {{- end }}

      [database]
      {{- if .Values.dependencies.postgresql.enabled }}
      DB_TYPE = postgres
      HOST = {{ printf "%v:5432" $pgHost }}
      NAME = {{ .Values.dependencies.postgresql.depconfig.postgresqlDatabase }}
      PASSWD = {{ .Values.dependencies.postgresql.depconfig.creds.postgresqlPassword | trimAll "\"" }}
      USER = {{ .Values.dependencies.postgresql.depconfig.postgresqlUsername }}
      {{- else }}
      DB_TYPE = sqlite3
      PATH = /data/forgejo.db
      {{- end }}
      {{- range $catindex, $catvalue := .Values.customConfig }}
      {{- if eq $catvalue.name "database" }}
      {{- range $index, $value := $catvalue.keys }}
      {{ $value.name }} = {{ $value.value }}
      {{- end }}
      {{- end }}
      {{- end }}

      [metrics]
      ENABLED = {{ .Values.metrics.main.enabled }}
      {{- range $catindex, $catvalue := .Values.customConfig }}
      {{- if eq $catvalue.name "metrics" }}
      {{- range $index, $value := $catvalue.keys }}
      {{ $value.name }} = {{ $value.value }}
      {{- end }}
      {{- end }}
      {{- end }}

      [repository]
      ROOT = /data/git/gitea-repositories
      {{- range $catindex, $catvalue := .Values.customConfig }}
      {{- if eq $catvalue.name "repository" }}
      {{- range $index, $value := $catvalue.keys }}
      {{ $value.name }} = {{ $value.value }}
      {{- end }}
      {{- end }}
      {{- end }}

      [security]
      INSTALL_LOCK = true
      ALLOWED_HOST_LIST = {{ .Values.config.ALLOWED_HOST_LIST }}
      {{- if .Values.configSecrets.SECRET_KEY }}
      SECRET_KEY = {{ .Values.configSecrets.SECRET_KEY }}
      {{- end }}
      {{- if .Values.configSecrets.INTERNAL_TOKEN }}
      INTERNAL_TOKEN = {{ .Values.configSecrets.INTERNAL_TOKEN }}
      {{- end }}
      {{- range $catindex, $catvalue := .Values.customConfig }}
      {{- if eq $catvalue.name "security" }}
      {{- range $index, $value := $catvalue.keys }}
      {{ $value.name }} = {{ $value.value }}
      {{- end }}
      {{- end }}
      {{- end }}

      [server]
      APP_DATA_PATH = /data
      DOMAIN = {{ $DOMAIN }}
      ENABLE_PPROF = false
      HTTP_PORT = {{ .Values.service.main.ports.main.targetPort }}
      PROTOCOL = http
      ROOT_URL = {{ $URL }}
      SSH_DOMAIN = {{ $DOMAIN }}
      SSH_LISTEN_PORT = {{ .Values.service.ssh.ports.ssh.targetPort }}
      SSH_PORT = {{ .Values.service.ssh.ports.ssh.port }}
      START_SSH_SERVER = true
      {{- if .Values.configSecrets.LFS_JWT_SECRET }}
      LFS_JWT_SECRET = {{ .Values.configSecrets.LFS_JWT_SECRET }}
      {{- end }}
      {{- range $catindex, $catvalue := .Values.customConfig }}
      {{- if eq $catvalue.name "server" }}
      {{- range $index, $value := $catvalue.keys }}
      {{ $value.name }} = {{ $value.value }}
      {{- end }}
      {{- end }}
      {{- end }}

      [oauth2]
      {{- if .Values.configSecrets.OAUTH2_JWT_SECRET }}
      JWT_SECRET = {{ .Values.configSecrets.OAUTH2_JWT_SECRET }}
      {{- end }}

      [session]
      PROVIDER = memory
      PROVIDER_CONFIG =

      {{- range $catindex, $catvalue := .Values.customConfig }}
      {{- if not ( or ( eq $catvalue.name "server" ) ( eq $catvalue.name "security" ) ( eq $catvalue.name "repository" ) ( eq $catvalue.name "metrics" ) ( eq $catvalue.name "database" ) ( eq $catvalue.name "cache" ) ( eq $catvalue.name "session" ) ( eq $catvalue.name "oauth2" ) ) }}
      [{{ $catvalue.name }}]
      {{- range $index, $value := $catvalue.keys }}
      {{ $value.name }} = {{ $value.value }}
      {{- end }}
      {{- end }}
      {{- end }}

init:
  enabled: true
  data:
    init_directory_structure.sh: |-
      #!/usr/bin/env bash

      set -euo pipefail

      set -x

      mkdir -p /data/git/.ssh
      chmod -R 700 /data/git/.ssh
      [ ! -d /data/gitea ] && mkdir -p /data/gitea/conf

      # prepare temp directory structure
      mkdir -p "${GITEA_TEMP}"
      chown -Rf {{ .Values.securityContext.container.runAsUser }}:{{ .Values.securityContext.pod.fsGroup }} "${GITEA_TEMP}"
      chmod ug+rwx "${GITEA_TEMP}"

      # Copy config file to writable volume
      cp /etc/gitea/conf/app.ini /data/gitea/conf/app.ini
      chown -Rf {{ .Values.securityContext.container.runAsUser }}:{{ .Values.securityContext.pod.fsGroup }} "/data"
      chmod a+rwx /data/gitea/conf/app.ini

      # Patch dockercontainer for dynamic users
      chown -Rf {{ .Values.securityContext.container.runAsUser }}:{{ .Values.securityContext.pod.fsGroup }} "/var/lib/gitea"

    configure_forgejo.sh: |-
      #!/usr/bin/env bash

      set -euo pipefail

      {{- if .Values.dependencies.postgresql.enabled }}
      function test_db_connection() {
        local RETRY=0
        local MAX=30

        echo 'Wait for database to become available...'
        until [ "${RETRY}" -ge "${MAX}" ]; do
          nc -vz -w2 {{ $pgHost }} 5432 && break
          RETRY=$[${RETRY}+1]
          echo "...not ready yet (${RETRY}/${MAX})"
        done

        if [ "${RETRY}" -ge "${MAX}" ]; then
          echo "Database not reachable after '${MAX}' attempts!"
          exit 1
        fi
      }

      test_db_connection
      {{- end }}

      echo '==== BEGIN FORGEJO MIGRATION ===='

      forgejo migrate

      echo '==== BEGIN FORGEJO CONFIGURATION ===='

      {{- if or .Values.admin.existingSecret (and .Values.admin.username .Values.admin.password) }}
      function configure_admin_user() {
        local ACCOUNT_ID=$(forgejo admin user list --admin | grep -e "\s\+${GITEA_ADMIN_USERNAME}\|{{ .Values.admin.email }}\s\+" | awk -F " " "{printf \$1}")
        if [[ -z "${ACCOUNT_ID}" ]]; then
          echo "No admin user '${GITEA_ADMIN_USERNAME}' found, neither email '{{ .Values.admin.email }}' is assigned to an admin. Creating now..."
          forgejo admin user create --admin --username "${GITEA_ADMIN_USERNAME}" --password "${GITEA_ADMIN_PASSWORD}" --email {{ .Values.admin.email | quote }} --must-change-password=false
          echo '...created.'
        else
          echo "Admin account '${GITEA_ADMIN_USERNAME}' or email {{ .Values.admin.email }} already exist. Running update to sync password..."
          forgejo admin user change-password --username "${GITEA_ADMIN_USERNAME}" --password "${GITEA_ADMIN_PASSWORD}"
          echo '...password sync done.'
        fi
      }

      configure_admin_user
      {{- end }}

      {{- if .Values.ldap.enabled }}
      function configure_ldap() {
        local LDAP_NAME={{ (printf "%s" .Values.ldap.name) | squote }}
        local AUTH_ID=$(forgejo admin auth list --vertical-bars | grep -E "\|${LDAP_NAME}\s+\|" | grep -iE '\|LDAP \(via BindDN\)\s+\|' | awk -F " " "{print \$1}")

        if [[ -z "${AUTH_ID}" ]]; then
          echo "No ldap configuration found with name '${LDAP_NAME}'. Installing it now..."
          forgejo admin auth add-ldap {{- include "forgejo.ldap_settings" . | indent 1 }}
          echo '...installed.'
        else
          echo "Existing ldap configuration with name '${LDAP_NAME}': '${AUTH_ID}'. Running update to sync settings..."
          forgejo admin auth update-ldap --id "${AUTH_ID}" {{- include "forgejo.ldap_settings" . | indent 1 }}
          echo '...sync settings done.'
        fi
      }

      configure_ldap
      {{- end }}

      {{- if .Values.oauth.enabled }}
      function configure_oauth() {
        local OAUTH_NAME={{ (printf "%s" .Values.oauth.name) | squote }}
        local AUTH_ID=$(forgejo admin auth list --vertical-bars | grep -E "\|${OAUTH_NAME}\s+\|" | grep -iE '\|OAuth2\s+\|' | awk -F " " "{print \$1}")

        if [[ -z "${AUTH_ID}" ]]; then
          echo "No oauth configuration found with name '${OAUTH_NAME}'. Installing it now..."
          forgejo admin auth add-oauth {{- include "forgejo.oauth_settings" . | indent 1 }}
          echo '...installed.'
        else
          echo "Existing oauth configuration with name '${OAUTH_NAME}': '${AUTH_ID}'. Running update to sync settings..."
          forgejo admin auth update-oauth --id "${AUTH_ID}" {{- include "forgejo.oauth_settings" . | indent 1 }}
          echo '...sync settings done.'
        fi
      }

      configure_oauth
      {{- end }}

      echo '==== END FORGEJO CONFIGURATION ===='

{{- define "forgejo.ldap_settings" -}}
--name {{ .Values.ldap.name | quote }}
--security-protocol {{ .Values.ldap.securityProtocol | quote }}
--host {{ .Values.ldap.host | quote }}
--port {{ .Values.ldap.port | quote }}
--user-search-base {{ .Values.ldap.userSearchBase | quote }}
--user-filter {{ .Values.ldap.userFilter | squote }}
--email-attribute {{ .Values.ldap.emailAttribute | quote }}
--admin-filter {{ .Values.ldap.adminFilter | quote }}
--username-attribute {{ .Values.ldap.usernameAttribute | quote }}
{{- if .Values.ldap.bindDn }}
--bind-dn {{ .Values.ldap.bindDn | quote }}
{{- end }}
{{- if .Values.ldap.bindPassword }}
--bind-password {{ .Values.ldap.bindPassword | quote }}
{{- end }}
{{- if .Values.ldap.sshPublicKeyAttribute }}
--ssh-public-key-attribute {{ .Values.ldap.sshPublicKeyAttribute | quote }}
{{- end }}
{{- end }}

{{- define "forgejo.oauth_settings" -}}
--name {{ .Values.oauth.name | quote }}
--provider {{ .Values.oauth.provider | quote }}
--key {{ .Values.oauth.key | quote }}
--secret {{ .Values.oauth.secret | quote }}
{{- if .Values.oauth.autoDiscoverUrl }}
--auto-discover-url {{ .Values.oauth.autoDiscoverUrl | quote }}
{{- end }}
{{- if .Values.oauth.useCustomUrls }}
--use-custom-urls
{{- end }}
{{- if .Values.oauth.customAuthUrl }}
--custom-auth-url {{ .Values.oauth.customAuthUrl | quote }}
{{- end }}
{{- if .Values.oauth.customTokenUrl }}
--custom-token-url {{ .Values.oauth.customTokenUrl | quote }}
{{- end }}
{{- if .Values.oauth.customProfileUrl }}
--custom-profile-url {{ .Values.oauth.customProfileUrl | quote }}
{{- end }}
{{- if .Values.oauth.customEmailUrl }}
--custom-email-url {{ .Values.oauth.customEmailUrl | quote }}
{{- end }}
{{- end }}

{{- end -}}
