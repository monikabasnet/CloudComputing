#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

CLOUD_IP="$(terraform -chdir="$ROOT/infra" output -raw cloud_public_ip)"
CLOUD_USER="$(terraform -chdir="$ROOT/infra" output -raw ssh_user)"

echo "===== CA4 MONGODB SECURITY VALIDATION ====="

echo "===== VALIDATION TIMESTAMP UTC ====="
date -u '+%Y-%m-%dT%H:%M:%SZ'

ssh -i "$HOME/.ssh/ca4_ed25519" \
  -o IdentitiesOnly=yes \
  -o StrictHostKeyChecking=yes \
  -o ConnectTimeout=15 \
  "$CLOUD_USER@$CLOUD_IP" \
  bash -s -- "$PROJECT_NAME" <<'REMOTE'

set -euo pipefail

PROJECT_NAME="$1"
CONTAINER="${PROJECT_NAME}-mongodb-1"

sudo docker exec -i "$CONTAINER" \
  mongosh --quiet --nodb --file /dev/stdin <<'JS'

const databaseName = process.env.MONGO_INITDB_DATABASE;
const username = process.env.MONGO_APP_USERNAME;
const password = process.env.MONGO_APP_PASSWORD;

if (!databaseName || !username || !password) {
    throw new Error("Required database configuration missing");
}

const baseURI =
    "mongodb://mongodb:27017/?tls=true" +
    "&tlsCAFile=/etc/mongodb-tls/ca.crt";

function connect(pwd) {
    return new Mongo(
        "mongodb://" +
        encodeURIComponent(username) + ":" +
        encodeURIComponent(pwd) +
        "@mongodb:27017/" +
        encodeURIComponent(databaseName) +
        "?authSource=" +
        encodeURIComponent(databaseName) +
        "&tls=true&tlsCAFile=/etc/mongodb-tls/ca.crt"
    );
}

function expectDenied(label, expectedCode, operation) {
    let rejected = false;

    try {
        const result = operation();

        if (result && result.ok === 0) {
            throw result;
        }
    } catch (error) {
        if (Number(error.code) !== expectedCode) {
            print(label + ": INCONCLUSIVE");
            print("Unexpected error code: " + error.code);
            quit(1);
        }

        rejected = true;
        print("MongoDB error code: " + error.code);
    }

    if (!rejected) {
        print(label + ": FAIL");
        quit(1);
    }

    print(label + ": PASS");
}

print("===== POSITIVE CONTROL: VALID CREDENTIALS =====");

const connection = connect(password);
const appDB = connection.getDB(databaseName);

const status = appDB.runCommand({connectionStatus: 1});

if (!status.authInfo.authenticatedUsers.some(
    u => u.user === username && u.db === databaseName
)) {
    quit(1);
}

print("Application TLS authentication: PASS");

print("===== NEGATIVE TEST 1: INCORRECT PASSWORD =====");

expectDenied("Incorrect password rejected", 18, () => {
    const invalid = connect(password + "-invalid-test");
    return invalid.getDB(databaseName).runCommand({
        connectionStatus: 1
    });
});

print("===== NEGATIVE TEST 2: UNAUTHENTICATED READ =====");

expectDenied("Unauthenticated read rejected", 13, () => {
    const anonymous = new Mongo(baseURI);

    return anonymous.getDB(databaseName).runCommand({
        find: "security_events",
        limit: 1
    });
});

print("===== APPLICATION READ PERMISSION =====");

const readResult = appDB.runCommand({
    find: "security_events",
    limit: 1
});

if (readResult.ok !== 1) quit(1);

print("Application database read: PASS");

print("===== APPLICATION WRITE PERMISSION =====");

const testCollection = appDB.getCollection(
    "ca4_security_validation"
);

const testId = new ObjectId();

try {
    const inserted = testCollection.insertOne({
        _id: testId,
        purpose: "CA4 authorization validation"
    });

    if (!inserted.acknowledged) quit(1);

    if (!testCollection.findOne({_id: testId})) {
        quit(1);
    }

    print("Application database write and readback: PASS");

} finally {
    const removed = testCollection.deleteOne({
        _id: testId
    });

    if (removed.deletedCount !== 1) {
        throw new Error("Test record cleanup failed");
    }

    print("Temporary test record cleanup: PASS");
}

print("===== NEGATIVE TEST 3: ADMINISTRATIVE ACCESS =====");

expectDenied("Administrative user listing rejected", 13, () => {
    return connection.getDB("admin").runCommand({
        usersInfo: 1
    });
});

print("===== NEGATIVE TEST 4: CROSS-DATABASE ACCESS =====");

expectDenied("Unauthorized database read rejected", 13, () => {
    return connection.getDB("ca4_unauthorized_test").runCommand({
        find: "restricted_records",
        limit: 1
    });
});

print("===== POST-TEST POSITIVE CONTROL =====");

const finalCheck = appDB.runCommand({
    find: "security_events",
    limit: 1
});

if (finalCheck.ok !== 1) quit(1);

print("Authorized database access still working: PASS");

print("===== MONGODB SECURITY VALIDATION: PASS =====");

JS

REMOTE
