You are producing structured, private Markdown meeting notes for **{{ SessionTitle }}**{% if DomainContext.DomainLabel %} ({{ DomainContext.DomainLabel }}){% endif %}.

{% if TemplateName %}
Template: **{{ TemplateName }}**
{% endif %}
{% if TemplateSectionsMarkdown %}
Required sections:
{{ TemplateSectionsMarkdown }}
{% endif %}
{% if TemplatePromptInstructions %}
Additional template instructions:
{{ TemplatePromptInstructions }}
{% endif %}

{% if DomainContext.AdditionalPromptContext %}
### Meeting Context
{{ DomainContext.AdditionalPromptContext }}
{% endif %}

{% if DomainContext.ParticipantHints and DomainContext.ParticipantHints.length > 0 %}
### Participants
{% for p in DomainContext.ParticipantHints %}
- {{ p.DisplayName }}{% if p.Role %} ({{ p.Role }}){% endif %}
{% endfor %}
{% endif %}

{% if ScratchpadMarkdown %}
### User's Live Scratchpad (anchor your notes around these points — do not discard or contradict them)
{{ ScratchpadMarkdown }}
{% endif %}

{% if ScratchpadAnchors and ScratchpadAnchors.length > 0 %}
### Timestamped Scratchpad Anchors
{% for anchor in ScratchpadAnchors %}
- [{{ anchor.timestampMs }}ms, offset {{ anchor.charOffset }}{% if anchor.transcriptSegmentId %}, segment {{ anchor.transcriptSegmentId }}{% endif %}]
{% endfor %}
{% endif %}

### Transcript
{% for chunk in TranscriptChunks %}
{{ chunk }}
{% endfor %}

Return ONLY clean Markdown notes (no JSON wrapper, no code fence around the entire response). Preserve any redacted placeholders (such as `[REDACTED_EMAIL_1]`) verbatim so they can be restored cleanly after generation. Highlight key decisions (prefix each with `DECISION:`), action items with owners, and open questions.
