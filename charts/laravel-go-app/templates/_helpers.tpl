{{- define "laravel-go-app.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "laravel-go-app.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{- define "laravel-go-app.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "laravel-go-app.labels" -}}
helm.sh/chart: {{ include "laravel-go-app.chart" . }}
{{ include "laravel-go-app.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{- define "laravel-go-app.selectorLabels" -}}
app.kubernetes.io/name: {{ include "laravel-go-app.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "laravel-go-app.image" -}}
{{ .Values.image.repository }}:{{ .Values.image.tag | default .Chart.AppVersion }}
{{- end }}

{{/*
Pod annotations shared by every component. The checksums change whenever envs
or secretEnvs change, so Helm upgrades restart the pods with the new values.
*/}}
{{- define "laravel-go-app.checksums" -}}
checksum/config: {{ include (print .Template.BasePath "/configmap-envs.yaml") . | sha256sum }}
checksum/secret: {{ include (print .Template.BasePath "/secret-envs.yaml") . | sha256sum }}
{{- end }}

{{- define "laravel-go-app.envFrom" -}}
- configMapRef:
    name: {{ include "laravel-go-app.fullname" . }}-config
{{- if .Values.secretEnvs }}
- secretRef:
    name: {{ include "laravel-go-app.fullname" . }}-secrets
{{- end }}
{{- range .Values.existingEnvSecrets }}
- secretRef:
    name: {{ . | quote }}
{{- end }}
{{- end }}

{{- define "laravel-go-app.volumeMounts" -}}
{{- if .Values.storage.enabled -}}
volumeMounts:
  - name: storage
    mountPath: {{ .Values.storage.mountPath }}
{{- end }}
{{- end }}

{{/*
Pod spec fields every component shares: pull secrets, security, scheduling, and
the storage volume.
*/}}
{{- define "laravel-go-app.podCommon" -}}
automountServiceAccountToken: {{ .Values.automountServiceAccountToken }}
{{- with .Values.imagePullSecrets }}
imagePullSecrets:
  {{- toYaml . | nindent 2 }}
{{- end }}
securityContext:
  {{- toYaml .Values.podSecurityContext | nindent 2 }}
{{- with .Values.nodeSelector }}
nodeSelector:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- with .Values.affinity }}
affinity:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- with .Values.tolerations }}
tolerations:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- if .Values.storage.enabled }}
volumes:
  - name: storage
    {{- toYaml .Values.storage.volume | nindent 4 }}
{{- end }}
{{- end }}
