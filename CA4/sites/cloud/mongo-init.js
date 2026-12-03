const databaseName = process.env.MONGO_INITDB_DATABASE;
const username = process.env.MONGO_APP_USERNAME;
const password = process.env.MONGO_APP_PASSWORD;

if (!databaseName || !username || !password) {
    throw new Error("Required application database configuration is missing");
}

const applicationDB = db.getSiblingDB(databaseName);

applicationDB.createUser({
    user: username,
    pwd: password,
    roles: [
        {
            role: "readWrite",
            db: databaseName
        }
    ]
});

print("CA4 restricted application database user created");
