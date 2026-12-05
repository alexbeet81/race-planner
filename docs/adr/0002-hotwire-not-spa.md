# Hotwire, not React or Vue

The planner must update live when a teammate edits a race. We considered React and Vue, but kept Rails + Hotwire: Turbo Streams broadcast changes to every open page and Stimulus covers the small interactions, with no Node build or JSON API. The schedule is calculated on the server in Ruby so every teammate sees the same numbers. If a single screen outgrows Stimulus, the escape hatch is a React island on that screen (or Inertia-Rails), not a rewrite.
