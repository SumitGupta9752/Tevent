Firestore Migration Scripts

Prerequisites
- Node.js 18+
- Service account JSON with Firestore access
- Set GOOGLE_APPLICATION_CREDENTIALS to the JSON path
- Optional: set FIREBASE_PROJECT_ID

Install
- cd scripts
- npm install

Run Dry Run
- npm run migrate:dry-run

Run Commit
- npm run migrate:commit

What the migration does
- Normalizes users documents
  - Renames profilepic -> profileImage
  - Removes role and userId fields
  - Writes roles as lowercase array values
- Creates/updates root collections
  - vendors
  - planners
  - hosts
- Uses merge writes to avoid overwriting existing valid role docs

Role mapping
- EventPlanner or event planner -> planner
- vendor -> vendor
- event hoster / eventhoster / host -> host
