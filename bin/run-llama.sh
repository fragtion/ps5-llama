#!/bin/sh
# What llama-server.service runs: the run-llama-<mode>.sh that llm-mode picked last (qwen4 if none was picked).
# If that mode's model file isn't there (a drive or share that isn't mounted, for example after a reboot), it
# starts qwen4 instead of failing over and over.
B=/root/bin
M=$(cat /root/llm/mode 2>/dev/null)
[ -f "$B/run-llama-${M:-qwen4}.sh" ] || M=qwen4
F=$(sed -n 's/^ *-m \([^ ]*\).*/\1/p' "$B/run-llama-$M.sh" | head -1)
if [ "$M" != qwen4 ] && [ ! -r "$F" ]; then
  echo "run-llama.sh: $F is missing, so $M can't start: starting qwen4"
  M=qwen4
fi
# a mode with tighter kernel memory settings (qwen4-drafting) saved the usual ones here: put them back first
[ -s /run/llm-sysctl ] && sysctl -q -p /run/llm-sysctl && rm -f /run/llm-sysctl
echo "$M" > /run/llm-mode   # what is really running; llm-mode and the dashboard read it
exec "$B/run-llama-$M.sh"
