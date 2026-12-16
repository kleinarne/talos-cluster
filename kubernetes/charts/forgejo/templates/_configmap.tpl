{{/* Define the configmap */}}
{{- define "forgejo.configmap" -}}
enabled: true
data:
  GITEA_APP_INI: "/data/gitea/conf/app.ini"
  GITEA_CUSTOM: "/data/gitea"
  GITEA_WORK_DIR: "/data"
  GITEA_TEMP: "/tmp/gitea"
  SSH_PORT: {{ .Values.service.ssh.ports.ssh.port | quote }}
  SSH_LISTEN_PORT: {{ .Values.service.ssh.ports.ssh.targetPort | quote }}
  TMPDIR: "/tmp/gitea"
  GNUPGHOME: "/data/git/.gnupg"
{{- end -}}
