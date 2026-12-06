#!/usr/bin/env bash
# Claude Code status line: Model | Thinking | Context | Session | Reset | Weekly. Needs jq.
# Colours: cyan = model/thinking, yellow = context, magenta = session/reset, green = weekly.
jq -r '
  def dec1: (. * 10 | round) as $n | "\($n / 10 | floor).\($n % 10)";
  def c($code): "\u001b[\($code)m\(.)\u001b[0m";
  def pct: if . == null then "–" else "\(dec1)%" end;
  (.context_window.current_usage // {}) as $u
  | (($u.input_tokens // 0) + ($u.cache_creation_input_tokens // 0) + ($u.cache_read_input_tokens // 0)) as $ctx
  | (.rate_limits.five_hour.resets_at // null) as $r
  | (if $r == null then "–" else (($r - now) | if . < 0 then 0 else . end | floor) as $s
      | "\($s / 3600 | floor)hr \($s % 3600 / 60 | floor)m" end) as $reset
  | [ ("Model: \(.model.display_name // "?")" | c(36)),
      ("Thinking: \(.effort.level // "default")" | c(36)),
      ("Context: \($ctx / 1000 | dec1)k" | c(33)),
      ("Session: \(.rate_limits.five_hour.used_percentage | pct)" | c(35)),
      ("Reset: \($reset)" | c(35)),
      ("Weekly: \(.rate_limits.seven_day.used_percentage | pct)" | c(32)) ]
  | join(" | ")
'
