import json
import os
import unittest
import yaml


def load_docs(path):
    with open(path, "r", encoding="utf-8") as f:
        return [d for d in yaml.safe_load_all(f) if d]


class TestVeleroManifests(unittest.TestCase):
    def test_core_files_exist(self):
        required = [
            "README.md",
            "Makefile",
            ".github/workflows/ci.yml",
            "config/production.env.example",
            "backup-storage-location.yaml",
            "volume-snapshot-location.yaml",
            "schedule.yaml",
            "backup-on-demand.yaml",
            "restore-sample.yaml",
            "velero-helm-values.yaml",
            "iam-policy.json",
            "examples/test-app.yaml",
            "scripts/verify-restore.sh",
        ]
        for path in required:
            self.assertTrue(os.path.exists(path), f"{path} must be present")

    def test_all_yaml_parses(self):
        yaml_files = [f for f in os.listdir(".") if f.endswith((".yaml", ".yml"))]
        yaml_files.append("examples/test-app.yaml")
        for path in yaml_files:
            docs = load_docs(path)
            self.assertGreater(len(docs), 0, path)

    def test_iam_policy_valid_json(self):
        with open("iam-policy.json", "r", encoding="utf-8") as f:
            policy = json.load(f)
        self.assertEqual(policy["Version"], "2012-10-17")
        actions = {a for stmt in policy["Statement"] for a in stmt["Action"]}
        self.assertIn("s3:PutObject", actions)
        self.assertIn("s3:GetObject", actions)
        self.assertIn("ec2:CreateSnapshot", actions)
        self.assertIn("kms:Encrypt", actions)

    def test_helm_values_match_storage_location(self):
        bsl = load_docs("backup-storage-location.yaml")[0]
        values = load_docs("velero-helm-values.yaml")[0]
        helm_bsl = values["configuration"]["backupStorageLocation"][0]
        self.assertEqual(helm_bsl["name"], bsl["metadata"]["name"])
        self.assertEqual(helm_bsl["bucket"], bsl["spec"]["objectStorage"]["bucket"])


if __name__ == "__main__":
    unittest.main()
