# Run using bin/ci. Mirrors .github/workflows/ci.yml.

CI.run do
  step "Setup", "bin/setup --skip-server"

  step "Style: Ruby", "bin/rubocop"
  step "Style: Comments", "bin/check-comments"

  step "Security: Importmap vulnerability audit", "bin/importmap audit"
  step "Security: Brakeman code analysis", "bin/brakeman --quiet --no-pager --exit-on-warn --exit-on-error"

  step "Tests: Rails", "bin/rails db:test:prepare test"
  step "Tests: System", "bin/rails test:system"
end
