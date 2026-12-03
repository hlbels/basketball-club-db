# Country Basketball Club System

COMP 353 main project. Our PHP app connects to the group's MySQL database on Concordia's ENCS server.

## How to run it

1. Open the `basketball-club-db` folder in VS Code. If you're off campus, connect to Concordia VPN.
2. In the main `basketball-club-db` folder, create `config.local.php` beside `config.example.php`. We committed the example file. The local config stays on your computer.
3. Copy everything from `config.example.php` into `config.local.php`. The host, port, schema, and MySQL username are already filled in. Set `password` to the group MySQL password from the ENCS email. Set `app_key` to a separate key of at least 12 characters. Leave `mail_enabled` set to `false` for our demo.

You can create the config from PowerShell if the file doesn't exist yet:

```powershell
Copy-Item .\config.example.php .\config.local.php
```

If `php -v` works and `php -m` lists `pdo_mysql`, run these from the project folder:

```powershell
php .\Deployment\check.php
php -S 127.0.0.1:8080 -t web
```

If you're using standalone PHP from a downloaded ZIP, copy the full path to `php.exe` and use this in the VS Code PowerShell terminal:

```powershell
$phpExe = "C:\path\to\extracted-php\php.exe"
$phpExt = Join-Path (Split-Path $phpExe) "ext"
$phpOptions = @("-d", "extension_dir=$phpExt", "-d", "extension=pdo_mysql")
& $phpExe @phpOptions -m | Select-String "pdo_mysql"
& $phpExe @phpOptions .\Deployment\check.php
& $phpExe @phpOptions -S 127.0.0.1:8080 -t web
```

Run the server command after the connection check passes. Leave the terminal open, go to <http://127.0.0.1:8080>, and sign in with your `app_key`.

We use the data already on Concordia's server. If the check prints the server and schema but then reports a missing table or view, PHP connected successfully. Check [the application migration](Deployment/01_application_schema.sql) for the missing database object. For example, Annual Measurements uses `v_MeasurementsDue`, Payments uses `v_PaymentSummary`, and NBA Appearances uses `v_NBAPerformance`. Check with the group before applying changes to the shared schema. The sample-data script is for an empty test database.

## What we'll demo

1. **Overview** - Sign in and show the club counts, annual measurements due, and upcoming sessions from the live database.
2. **Records (Q1-Q7)** - Show how we create, view, edit, and delete test records for locations, personnel, families, club members, and team formations. Show player assignment and payment entry. For the club member example, show the starting location and measurement saved with the registration.
3. **Reports (Q8-Q19)** - Open the reports from the menu. Show Q15 for the club summary, then Q17–Q19. Prepare a member number for Q13 and a location and date range for Q16. Q19 also takes a date range. If we use the supplied fixtures, member `1001`, `Montreal Head`, and July 21–31, 2026 are examples to try.
4. **Integrity (Q20-Q21)** - Open the player-assignment trigger. Use two prepared scheduled sessions on the same day, one hour apart. Try assigning the same eligible player to the second session and show that the database rejects the conflict.
5. **Notifications (Q22)** - Select the date range for a scheduled session with assigned players, generate email previews, and show the log. Run it again to show that it doesn't create duplicates. We'll keep live sending off for the demo.
