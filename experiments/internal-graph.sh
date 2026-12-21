#!/bin/bash
# Generate a standalone alternative, never load both crossover implementations.
set -euo pipefail
cd "$(dirname "$0")/.."
awk '
/^node.software-dsp.rules/ { print "node.filter-graph.rules = ["; match_rule=1; next }
/^      create-filter =/ { match_rule=0; print "      create-filter-graph = ["; next }
/^          filter.graph =/ { graph=1; print "        {"; next }
/^          capture.props/ { graph=0; print "      ]\n    }\n  }\n]\n"; next }
/^monitor.alsa.rules/ { policy=1 }
match_rule || policy {print}
graph {print substr($0,3)}
' native/85-imac-dsp.conf
