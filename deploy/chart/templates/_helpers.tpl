{{- define "kkn.name" -}}
kkn-board-api-{{ .Values.tenant }}
{{- end -}}

{{- define "kkn.selectorLabels" -}}
app: kkn-board-api
kkn-board/tenant: {{ .Values.tenant | quote }}
{{- end -}}

{{- define "kkn.labels" -}}
{{ include "kkn.selectorLabels" . }}
app.kubernetes.io/name: kkn-board-api
app.kubernetes.io/instance: {{ include "kkn.name" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end -}}

{{/* 스키마가 default가 아니면 host 필수 */}}
{{- define "kkn.tenantMapping" -}}
{{- if ne .Values.schema "default" -}}
{{ required "schema가 default가 아니면 host가 필요합니다" .Values.host }}={{ .Values.schema }}
{{- end -}}
{{- end -}}
