#!/bin/bash
# Send Test Alert
kubectl run --rm -i curl-alert-test --image=curlimages/curl --restart=Never -- curl -X POST http://teams-webhook-forwarder.monitoring.svc.cluster.local:5000/webhook \
  -H "Content-Type: application/json" \
  -d '{
    "status": "firing",
    "alerts": [
      {
        "status": "firing",
        "labels": {
          "alertname": "TestDummyNotification",
          "severity": "critical",
          "pod": "dummy-pod-001",
          "namespace": "monitoring",
          "instance": "test-instance"
        },
        "annotations": {
          "summary": "High Memory Usage Detected (Test)",
          "description": "This is a test notification to verify the Teams integration. Memory usage > 90%."
        },
        "startsAt": "2024-02-11T09:00:00Z",
        "endsAt": "0001-01-01T00:00:00Z"
      }
    ],
    "groupLabels": {
      "alertname": "TestDummyNotification"
    },
    "commonLabels": {
      "alertname": "TestDummyNotification",
      "severity": "critical"
    },
    "commonAnnotations": {
      "summary": "High Memory Usage Detected (Test)"
    },
    "version": "4",
    "receiver": "teams"
  }'
