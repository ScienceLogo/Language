#lang sciencelogo
workflow "Estimate a pendulum's period"
about "Divide the time for ten swings by ten."

; The names and ORCID below are illustrative.
author [
  name = "Ari Li"
  orcid = "0000-0000-0000-0001"
  affiliation = "Example Physics Lab"
  contribution = "Designed the timing protocol."
]
author [name = "Sam Rivera" contribution = "Wrote the calculation."]

performer analyst [role = "Calculate the period"]
stage Analyze by analyst from state [information = [elapsed = unknown]]
  do period with [seconds at information.elapsed] into information.period
end stage with state [information = [elapsed = unknown period = unknown]]

to period :seconds [output :seconds / 10]
