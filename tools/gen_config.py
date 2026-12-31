#!/usr/bin/env python3
"""Tworzy lib/app_config.dart z google-services.json i numeru kompilacji.

Klucz rodziny celowo NIE jest częścią aplikacji ani repozytorium.
"""
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PACKAGE = "pl.autoflota.autoflota"


def fail(msg):
    print("\n*** BŁĄD KONFIGURACJI ***\n" + msg + "\n")
    sys.exit(1)


gs_path = os.path.join(ROOT, "google-services.json")
if not os.path.exists(gs_path):
    fail("Brak danych Firebase. Dodaj sekret GOOGLE_SERVICES_JSON w ustawieniach "
         "repozytorium (Settings -> Secrets and variables -> Actions).")

with open(gs_path, encoding="utf-8-sig") as f:
    try:
        data = json.load(f)
    except Exception as e:  # noqa
        fail("Sekret GOOGLE_SERVICES_JSON nie jest poprawnym JSON-em: %s\n"
             "Wklej CAŁĄ zawartość pliku google-services.json." % e)

try:
    info = data["project_info"]
    pick = None
    for c in data["client"]:
        pkg = c.get("client_info", {}).get("android_client_info", {}).get("package_name")
        if pkg == PACKAGE:
            pick = c
    if pick is None:
        fail("W google-services.json nie ma aplikacji o nazwie pakietu %s.\n"
             "Zarejestruj w Firebase aplikację Android dokładnie z tą nazwą pakietu "
             "i pobierz plik ponownie." % PACKAGE)
    api_key = pick["api_key"][0]["current_key"]
    app_id = pick["client_info"]["mobilesdk_app_id"]
    sender = info["project_number"]
    project = info["project_id"]
    bucket = info.get("storage_bucket", "") or ""
except KeyError as e:
    fail("google-services.json ma nieoczekiwaną strukturę (brak pola %s)." % e)

build = int(os.environ.get("GITHUB_RUN_NUMBER", "0") or 0)
repo = os.environ.get("GITHUB_REPOSITORY", "")

out = """// PLIK GENEROWANY AUTOMATYCZNIE (tools/gen_config.py) - nie edytuj.
const String kFbApiKey = '%s';
const String kFbAppId = '%s';
const String kFbSenderId = '%s';
const String kFbProjectId = '%s';
const String kFbStorageBucket = '%s';
const int kBuildNumber = %d;
const String kVersionName = '2.1.%d';
const String kRepo = '%s';
""" % (api_key, app_id, sender, project, bucket, build, build, repo)

with open(os.path.join(ROOT, "lib", "app_config.dart"), "w", encoding="utf-8") as f:
    f.write(out)

print("Konfiguracja wygenerowana: projekt Firebase = %s, wersja 2.1.%d, repo = %s" % (project, build, repo))
