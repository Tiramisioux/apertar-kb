#!/bin/bash
echo "start $(date +%T)"
cmake --build ~/ApertarCore-build -j2 2>&1 | grep -E "error|FAILED|Built target apertar-core" | head -30
echo "done $(date +%T)"
