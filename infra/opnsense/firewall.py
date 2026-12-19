import base64
import csv
import http.client
import json
import ssl
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[2]
cert_file = root / "vms" / "PVE-01" / "opnsense.cer"


def request(path, data):
    connection = http.client.HTTPSConnection("192.168.100.254", context=context, timeout=30)
    try:
        connection.connect()
        certificate = connection.sock.getpeercert(binary_form=True)
        if not cert_file.exists():
            with cert_file.open("xb") as file:
                file.write(certificate)
        if certificate != cert_file.read_bytes():
            raise SystemExit("Сертификат OPNsense изменился. Ключ API не отправлен.")

        connection.request("POST", "/api/firewall/filter/" + path, json.dumps(data), headers)
        response = connection.getresponse()
        content = response.read()
        if response.status != 200:
            raise SystemExit(f"OPNsense {path} — HTTP {response.status} {response.reason}")
        return json.loads(content)
    finally:
        connection.close()


def apply_rules():
    result = request("search_rule", {
        "current": 1, "rowCount": -1, "searchPhrase": "SKUD-", "sort": {}
    })
    existing = {}
    for row in result["rows"]:
        name = row["description"]
        if not name.startswith("SKUD-"):
            continue
        if name in existing:
            raise SystemExit("Дубликат правила " + name)
        existing[name] = row["uuid"]

    with Path(__file__).with_name("rules.csv").open(encoding="utf-8-sig") as file:
        for rule in csv.DictReader(file):
            name = rule["description"]
            path = "add_rule"
            if name in existing:
                path = "set_rule/" + existing[name]
            rule.update(enabled="1", direction="in", ipprotocol="inet", quick="1")
            if rule["action"] == "block":
                rule["log"] = "1"
            result = request(path, {"rule": rule})
            if result.get("result") != "saved":
                raise SystemExit(f"{name} — {result}")

    result = request("apply", {})
    status = result.get("status") or result.get("result") or ""
    if status.strip().lower() != "ok":
        raise SystemExit(f"OPNsense — {result}")
    print("Правила OPNsense применены.")


if __name__ == "__main__":
    lines = Path(sys.argv[1]).read_text(encoding="utf-8-sig").splitlines()
    auth = dict(line.split("=", 1) for line in lines if "=" in line)
    token = base64.b64encode((auth["key"] + ":" + auth["secret"]).encode()).decode()
    headers = {
        "Authorization": "Basic " + token,
        "Content-Type": "application/json",
        "Accept": "application/json"
    }
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
    context.minimum_version = ssl.TLSVersion.TLSv1_2
    context.check_hostname = False
    context.verify_mode = ssl.CERT_NONE
    apply_rules()
