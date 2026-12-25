#!/usr/bin/env bash
# Talks to HolmesGPT in the cluster through its API (HOLMES_URL, HOLMES_API_KEY). The API keeps
# no conversations, so this keeps it in .holmes-conversation.json and sends it with each question.
# It streams the reply: only a streamed reply can stop and wait for approval; without streaming,
# HolmesGPT rejects every change that needs one.
#   ./holmes-chat.sh "question"               ask; follow-ups continue the conversation
#   ./holmes-chat.sh --new "question"         start a new conversation
#   ./holmes-chat.sh --approve ID             approve a change HolmesGPT is waiting on
#   ./holmes-chat.sh --deny ID "reason"       reject it
set -euo pipefail

STATE=.holmes-conversation.json

[ "${1:-}" = --new ] && { rm -f $STATE; shift; }

HISTORY=$(cat $STATE 2>/dev/null || echo null)

case "${1:-}" in
    --approve)
        BODY=$(jq -n --argjson h "$HISTORY" --arg id "$2" \
            '{ask: "", conversation_history: $h, enable_tool_approval: true, stream: true,
              tool_decisions: [{tool_call_id: $id, approved: true}]}') ;;
    --deny)
        BODY=$(jq -n --argjson h "$HISTORY" --arg id "$2" --arg why "${3:-}" \
            '{ask: "", conversation_history: $h, enable_tool_approval: true, stream: true,
              tool_decisions: [{tool_call_id: $id, approved: false, feedback: $why}]}') ;;
    *)
        BODY=$(jq -n --argjson h "$HISTORY" --arg q "$*" \
            '{ask: $q, conversation_history: $h, enable_tool_approval: true, stream: true}') ;;
esac

# The last event is the answer (ai_answer_end) or a stop for approval (approval_required).
RESPONSE=$(curl -sS --fail-with-body --no-buffer --max-time 900 $HOLMES_URL/api/chat \
    --header "Authorization: Bearer $HOLMES_API_KEY" \
    --header "Content-Type: application/json" --data "$BODY" |
    awk '/^event: /{e=$2} /^data: /{ if (e=="ai_answer_end" || e=="approval_required" || e=="error") d=substr($0,7) } END{print d}')

echo "$RESPONSE" | jq -e '.conversation_history' > $STATE.new && mv $STATE.new $STATE || rm -f $STATE.new

echo "$RESPONSE" | jq -r 'if .requires_approval then "HolmesGPT stopped before a change and waits for approval."
    else (.analysis // .description // .msg // .) end'

echo "$RESPONSE" | jq -r '.pending_approvals // [] | .[] |
    "\nWAITING FOR APPROVAL (id \(.tool_call_id)): \(.tool_name) \(.params | tostring)\n\(.description)"'
