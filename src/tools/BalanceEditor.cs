using System;
using System.Collections.Generic;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Web.Script.Serialization;
using System.Windows.Forms;

namespace BraveNewWorldTools
{
    internal sealed class Parameter
    {
        public string Key, Section, Label, Unit, Kind, Original, Pending;
        public double? Minimum, Maximum;
        public bool Changed { get { return Original != Pending; } }
    }

    internal sealed class Sqlite : IDisposable
    {
        [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
        private static extern int sqlite3_open_v2(byte[] path, out IntPtr database, int flags, IntPtr vfs);
        [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
        private static extern int sqlite3_close(IntPtr database);
        [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
        private static extern int sqlite3_busy_timeout(IntPtr database, int milliseconds);
        [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
        private static extern int sqlite3_prepare_v2(IntPtr database, byte[] sql, int length, out IntPtr statement, IntPtr tail);
        [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
        private static extern int sqlite3_step(IntPtr statement);
        [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
        private static extern int sqlite3_finalize(IntPtr statement);
        [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
        private static extern int sqlite3_bind_text(IntPtr statement, int index, byte[] text, int length, IntPtr destructor);
        [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
        private static extern IntPtr sqlite3_column_text(IntPtr statement, int index);
        [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
        private static extern IntPtr sqlite3_errmsg(IntPtr database);
        [DllImport("winsqlite3.dll", CallingConvention = CallingConvention.Cdecl)]
        private static extern int sqlite3_changes(IntPtr database);

        private IntPtr database;

        private Sqlite(string path, bool writable)
        {
            int result = sqlite3_open_v2(Utf8(path), out database, writable ? 2 : 1, IntPtr.Zero);
            if (result != 0)
            {
                string message = Error();
                Dispose();
                throw new IOException(message);
            }
            sqlite3_busy_timeout(database, 2500);
        }

        private static byte[] Utf8(string text) { return Encoding.UTF8.GetBytes(text + "\0"); }

        private static string StringAt(IntPtr pointer)
        {
            if (pointer == IntPtr.Zero) return null;
            int length = 0;
            while (Marshal.ReadByte(pointer, length) != 0) length++;
            byte[] bytes = new byte[length];
            Marshal.Copy(pointer, bytes, 0, length);
            return Encoding.UTF8.GetString(bytes);
        }

        private string Error() { return database == IntPtr.Zero ? "SQLite недоступна." : StringAt(sqlite3_errmsg(database)); }

        private IntPtr Prepare(string sql)
        {
            IntPtr statement;
            if (sqlite3_prepare_v2(database, Utf8(sql), -1, out statement, IntPtr.Zero) != 0)
                throw new IOException(Error());
            return statement;
        }

        private void Execute(string sql, params string[] values)
        {
            IntPtr statement = Prepare(sql);
            try
            {
                for (int i = 0; i < values.Length; i++)
                {
                    byte[] text = Utf8(values[i]);
                    if (sqlite3_bind_text(statement, i + 1, text, text.Length - 1, new IntPtr(-1)) != 0)
                        throw new IOException(Error());
                }
                if (sqlite3_step(statement) != 101) throw new IOException(Error());
            }
            finally { sqlite3_finalize(statement); }
        }

        public static List<Parameter> Read(string path, bool includeLegacyHouses = false)
        {
            using (Sqlite db = new Sqlite(path, false))
            {
                List<Parameter> rows = new List<Parameter>();
                string source = "parameters";
                if (includeLegacyHouses && db.HasLegacyHouses())
                    source = "(SELECT *, rowid AS rowid FROM parameters UNION ALL SELECT *, rowid AS rowid FROM legacy_house_parameters)";
                IntPtr statement = db.Prepare("SELECT key,section,label,unit,kind,value,minimum,maximum FROM " + source + " ORDER BY section,rowid");
                try
                {
                    int result;
                    while ((result = sqlite3_step(statement)) == 100)
                    {
                        string raw = StringAt(sqlite3_column_text(statement, 5));
                        rows.Add(new Parameter {
                            Key = StringAt(sqlite3_column_text(statement, 0)), Section = StringAt(sqlite3_column_text(statement, 1)),
                            Label = StringAt(sqlite3_column_text(statement, 2)), Unit = StringAt(sqlite3_column_text(statement, 3)),
                            Kind = StringAt(sqlite3_column_text(statement, 4)), Original = raw, Pending = raw,
                            Minimum = ParseBound(StringAt(sqlite3_column_text(statement, 6))),
                            Maximum = ParseBound(StringAt(sqlite3_column_text(statement, 7))),
                        });
                    }
                    if (result != 101) throw new IOException(db.Error());
                }
                finally { sqlite3_finalize(statement); }
                return rows;
            }
        }

        private bool HasLegacyHouses()
        {
            IntPtr statement = Prepare("SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'legacy_house_parameters'");
            try { return sqlite3_step(statement) == 100; }
            finally { sqlite3_finalize(statement); }
        }

        private static double? ParseBound(string value)
        {
            double number;
            return Double.TryParse(value, NumberStyles.Float, CultureInfo.InvariantCulture, out number) ? number : (double?)null;
        }

        public static void Save(string path, IEnumerable<Parameter> edits)
        {
            using (Sqlite db = new Sqlite(path, true))
            {
                db.Execute("BEGIN IMMEDIATE");
                try
                {
                    foreach (Parameter row in edits)
                    {
                        db.Execute("UPDATE parameters SET value = ? WHERE key = ? AND value = ?", row.Pending, row.Key, row.Original);
                        if (sqlite3_changes(db.database) != 1)
                            throw new IOException("Параметр изменился в другом редакторе. Открой базу заново.");
                    }
                    db.Execute("COMMIT");
                }
                catch
                {
                    db.Execute("ROLLBACK");
                    throw;
                }
            }
        }

        public static List<Parameter> ReadItems(string path)
        {
            List<Parameter> rows = Read(path);
            if (rows.Any(row => row.Key == "weapon.loot_chance") &&
                !rows.Any(row => row.Section == "Монтировка" || row.Section.StartsWith("Продукты · ") || row.Section.StartsWith("Аксессуары · ")))
                return rows;

            using (Sqlite db = new Sqlite(path, true))
            {
                db.Execute("BEGIN IMMEDIATE");
                try
                {
                    foreach (string product in new[] { "soda", "sandwich", "sausages", "cheese", "milk", "analog_watch", "digital_watch" })
                    {
                        string prefix = "item." + product + ".";
                        string section = product.EndsWith("_watch") ? "Аксессуары" : "Продукты";
                        db.Execute("UPDATE parameters SET section = ? WHERE key GLOB ?", section, prefix + "*");
                        db.AddItemField(prefix + "loot_chance", section, "Шанс добычи", "%", "real", "100", "0", "100");
                    }
                    db.Execute("UPDATE parameters SET section = 'Оружие' WHERE key LIKE 'weapon.%'");
                    db.AddItemField("weapon.grams", "Оружие", "Вес", "г", "int", "900", "1", "100000");
                    db.AddItemField("weapon.loot_chance", "Оружие", "Шанс добычи", "%", "real", "8", "0", "100");
                    db.Execute("COMMIT");
                }
                catch
                {
                    db.Execute("ROLLBACK");
                    throw;
                }
            }
            return Read(path);
        }

        private void AddItemField(string key, string section, string label, string unit, string kind, string value, string low, string high)
        {
            Execute("INSERT OR IGNORE INTO parameters (key, section, label, unit, kind, value, minimum, maximum) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
                key, section, label, unit, kind, value, low, high);
        }

        public static void MigrateHouses(string directory, string stockDirectory)
        {
            using (Sqlite world = new Sqlite(DataFiles.PathFor(directory, "world"), true))
            {
                world.Execute("BEGIN IMMEDIATE");
                try
                {
                    world.Execute("CREATE TABLE IF NOT EXISTS legacy_house_parameters AS SELECT * FROM parameters WHERE 0");
                    world.Execute("INSERT INTO legacy_house_parameters SELECT * FROM parameters AS active WHERE key GLOB 'house.*' " +
                        "AND NOT EXISTS (SELECT 1 FROM legacy_house_parameters AS archived WHERE archived.key = active.key)");
                    world.Execute("DELETE FROM parameters WHERE key GLOB 'house.*'");
                    world.Execute("DELETE FROM parameters WHERE key = 'map.shelter'");
                    world.Execute("COMMIT");
                }
                catch
                {
                    world.Execute("ROLLBACK");
                    throw;
                }
            }
            using (Sqlite balance = new Sqlite(DataFiles.PathFor(directory, "balance"), true))
                balance.AddMissingParameters(DataFiles.PathFor(stockDirectory, "balance"), "doors.window_*");
            using (Sqlite world = new Sqlite(DataFiles.PathFor(directory, "world"), true))
                world.AddMissingParameters(DataFiles.PathFor(stockDirectory, "world"), "map.garage_chance");
            AddEffectDefaults(DataFiles.PathFor(directory, "audio"), DataFiles.PathFor(stockDirectory, "audio"),
                "glass_break", "cloth_tear", "handsaw", "cook_knife", "cook_fry", "weather_rain", "weather_thunder", "television",
                "breathe", "wrap", "stitch", "dress", "scuff", "fall", "search", "pickup", "bite_food", "wash");
        }

        public static void MigrateZombiePopulation(string directory, string stockDirectory)
        {
            string balancePath = DataFiles.PathFor(directory, "balance");
            string stockBalancePath = DataFiles.PathFor(stockDirectory, "balance");
            string audioPath = DataFiles.PathFor(directory, "audio");
            string stockAudioPath = DataFiles.PathFor(stockDirectory, "audio");
            using (Sqlite balance = new Sqlite(balancePath, true))
            {
                balance.AddMissingParameters(stockBalancePath, "zombie.*");
                IntPtr versionQuery = balance.Prepare("PRAGMA main.user_version");
                int version;
                try
                {
                    if (sqlite3_step(versionQuery) != 100) throw new IOException(balance.Error());
                    version = int.Parse(StringAt(sqlite3_column_text(versionQuery, 0)), CultureInfo.InvariantCulture);
                }
                finally { sqlite3_finalize(versionQuery); }
                if (version < 2)
                {
                    balance.Execute("ATTACH DATABASE ? AS stock", stockBalancePath);
                    balance.Execute("BEGIN IMMEDIATE");
                    try
                    {
                        balance.Execute("UPDATE main.parameters SET value = (SELECT value FROM stock.parameters WHERE key = 'zombie.start_random') " +
                            "WHERE key = 'zombie.start_random' AND value IN ('8', '52')");
                        balance.Execute("UPDATE main.parameters SET value = (SELECT value FROM stock.parameters WHERE key = 'session.spawn_seconds') " +
                            "WHERE key = 'session.spawn_seconds' AND value = '20'");
                        balance.Execute("PRAGMA main.user_version = 2");
                        balance.Execute("COMMIT");
                    }
                    catch
                    {
                        balance.Execute("ROLLBACK");
                        throw;
                    }
                }
            }
            using (Sqlite world = new Sqlite(DataFiles.PathFor(directory, "world"), true))
                world.Execute("DELETE FROM parameters WHERE key = 'map.initial_zombies'");
            using (Sqlite audio = new Sqlite(audioPath, true))
                audio.AddMissingParameters(stockAudioPath, "audio.zombie_*");

            AddEffectDefaults(audioPath, stockAudioPath, "zombie_moan", "zombie_growl");
        }

        private static void AddEffectDefaults(string audioPath, string stockAudioPath, params string[] sounds)
        {
            Parameter effects = Read(audioPath).Single(row => row.Key == "audio.effects");
            var existing = DataFiles.Json.Deserialize<Dictionary<string, object>>(effects.Original);
            if (sounds.All(existing.ContainsKey)) return;
            Parameter stockEffects = Read(stockAudioPath).Single(row => row.Key == "audio.effects");
            var stock = DataFiles.Json.Deserialize<Dictionary<string, object>>(stockEffects.Original);
            foreach (string sound in sounds)
                if (!existing.ContainsKey(sound)) existing.Add(sound, stock[sound]);
            effects.Pending = DataFiles.Json.Serialize(existing);
            Save(audioPath, new[] { effects });
        }

        public static void MigrateDisplay(string path, string stockPath)
        {
            using (Sqlite db = new Sqlite(path, true))
            {
                db.Execute("ATTACH DATABASE ? AS stock", stockPath);
                db.Execute("BEGIN IMMEDIATE");
                try
                {
                    db.Execute("UPDATE main.parameters SET value = (SELECT value FROM stock.parameters WHERE key = 'session.fullscreen') " +
                        "WHERE key = 'session.fullscreen' AND value = 'false' " +
                        "AND NOT EXISTS (SELECT 1 FROM main.parameters WHERE key = 'session.resolution')");
                    db.Execute("INSERT OR IGNORE INTO main.parameters SELECT * FROM stock.parameters WHERE key = 'session.resolution'");
                    db.Execute("COMMIT");
                }
                catch
                {
                    db.Execute("ROLLBACK");
                    throw;
                }
            }
        }

        public static void MigrateCombat(string directory, string stockDirectory)
        {
            string itemsPath = DataFiles.PathFor(directory, "items");
            string stockItemsPath = DataFiles.PathFor(stockDirectory, "items");
            MigrateCombatStat(itemsPath, stockItemsPath, "weapon.damage", "weapon.damage_deviation");
            using (Sqlite db = new Sqlite(itemsPath, true))
            {
                db.Execute("ATTACH DATABASE ? AS stock", stockItemsPath);
                db.Execute("UPDATE main.parameters SET (value, label) = " +
                    "(SELECT value, label FROM stock.parameters WHERE key = 'weapon.door_damage') " +
                    "WHERE key = 'weapon.door_damage' AND CAST(value AS INTEGER) = 1");
                db.Execute("INSERT OR IGNORE INTO main.parameters SELECT * FROM stock.parameters " +
                    "WHERE key = 'weapon.type' OR key GLOB 'weapon_axe.*' OR key GLOB 'weapon_hammer.*'");
            }
            MigrateCombatStat(DataFiles.PathFor(directory, "balance"), DataFiles.PathFor(stockDirectory, "balance"),
                "zombie.health", "zombie.health_deviation");
        }

        private static void MigrateCombatStat(string path, string stockPath, string stat, string deviation)
        {
            using (Sqlite db = new Sqlite(path, true))
            {
                db.Execute("ATTACH DATABASE ? AS stock", stockPath);
                db.Execute("BEGIN IMMEDIATE");
                try
                {
                    db.Execute("UPDATE main.parameters SET (value, label) = (SELECT value, label FROM stock.parameters WHERE key = ?) " +
                        "WHERE key = ? AND NOT EXISTS (SELECT 1 FROM main.parameters WHERE key = ?)", stat, stat, deviation);
                    if (stat == "weapon.damage")
                        db.Execute("UPDATE main.parameters SET value = CAST(CAST(value AS REAL) * 0.5 AS TEXT), " +
                            "minimum = (SELECT minimum FROM stock.parameters WHERE key = 'weapon.range') " +
                            "WHERE key = 'weapon.range' AND NOT EXISTS (SELECT 1 FROM main.parameters WHERE key = ?)", deviation);
                    db.Execute("INSERT OR IGNORE INTO main.parameters SELECT * FROM stock.parameters WHERE key = ?", deviation);
                    db.Execute("COMMIT");
                }
                catch
                {
                    db.Execute("ROLLBACK");
                    throw;
                }
            }
        }

        public static void MigrateBalanceDefaults(string path, string stockPath)
        {
            using (Sqlite db = new Sqlite(path, true))
            {
                db.Execute("ATTACH DATABASE ? AS stock", stockPath);
                db.Execute("UPDATE main.parameters AS current SET value = " +
                    "(SELECT value FROM stock.parameters WHERE key = current.key) WHERE " +
                    "(key = 'player.walk_speed' AND CAST(value AS REAL) IN (222, 44.44444444444444)) OR " +
                    "(key = 'zombie.speed_min' AND CAST(value AS REAL) = 80) OR " +
                    "(key = 'zombie.speed_max' AND CAST(value AS REAL) = 96) OR " +
                    "(key = 'zombie.damage' AND CAST(value AS INTEGER) = 16) OR " +
                    "(key = 'doors.strength' AND CAST(value AS INTEGER) = 3) OR " +
                    "(key = 'doors.window_strength' AND CAST(value AS INTEGER) = 1) OR " +
                    "(key = 'survival.hunger_rate' AND CAST(value AS REAL) = 0.2) OR " +
                    "(key = 'fatigue.walk_per_hour' AND CAST(value AS REAL) = 5.0) OR " +
                    "(key = 'fatigue.run_per_hour' AND CAST(value AS REAL) = 17.0) OR " +
                    "(key = 'fatigue.attack_points' AND CAST(value AS REAL) = 0.4) OR " +
                    "(key = 'fatigue.chop_per_hour' AND CAST(value AS REAL) = 22.0) OR " +
                    "(key = 'survival.thirst_rate' AND CAST(value AS REAL) = 0.35)");
                db.Execute("UPDATE main.parameters AS current SET label = (SELECT label FROM stock.parameters WHERE key = current.key) " +
                    "WHERE key IN ('zombie.damage', 'doors.strength', 'sewing.repair_points', 'survival.carry_limit')");
                db.Execute("UPDATE main.parameters SET value = (SELECT value FROM stock.parameters WHERE key = 'sewing.repair_points') " +
                    "WHERE key = 'sewing.repair_points' AND CAST(value AS INTEGER) = 25 " +
                    "AND NOT EXISTS (SELECT 1 FROM main.parameters WHERE key = 'sewing.needle_wear')");
                db.Execute("INSERT OR IGNORE INTO main.parameters SELECT * FROM stock.parameters " +
                    "WHERE key GLOB 'unarmed.*' OR key GLOB 'survival.health_recovery_*' " +
                    "OR key = 'survival.clothing_wear_per_hit' OR key = 'zombie.damage_spread' OR key GLOB 'zombie_hit.*' " +
                    "OR key GLOB 'sewing.*' OR key GLOB 'injury.*' OR key = 'zombie.player_reanimation_minutes' " +
                    "OR key GLOB 'storage.*' OR key = 'doors.garage_strength' OR key GLOB 'woodcutting.*' OR key GLOB 'fatigue.*' " +
                    "OR key GLOB 'running.*' OR key GLOB 'strength.*' OR key GLOB 'overload.*' OR key GLOB 'weather.*' OR key GLOB 'cooking.*' " +
                    "OR key GLOB 'lighting.*' OR key GLOB 'sadness.*' " +
                    "OR key IN ('player.fence_vault_cost', 'player.vision_degrees')");
                db.Execute("DELETE FROM main.parameters WHERE key IN ('player.run_speed', 'zombie.shelter_margin', 'sewing.wash_item_seconds')");
            }
        }

        public static void MigrateSkillSettings(string directory, string stockDirectory)
        {
            using (Sqlite db = new Sqlite(DataFiles.PathFor(directory, "items"), true))
            {
                db.Execute("ATTACH DATABASE ? AS balance", DataFiles.PathFor(directory, "balance"));
                db.Execute("ATTACH DATABASE ? AS stock_balance", DataFiles.PathFor(stockDirectory, "balance"));
                db.Execute("ATTACH DATABASE ? AS stock_items", DataFiles.PathFor(stockDirectory, "items"));
                db.Execute("BEGIN IMMEDIATE");
                try
                {
                    db.Execute("INSERT OR IGNORE INTO balance.parameters " +
                        "SELECT stock.key, stock.section, stock.label, stock.unit, stock.kind, " +
                        "COALESCE(legacy.value, stock.value), stock.minimum, stock.maximum " +
                        "FROM stock_balance.parameters AS stock LEFT JOIN main.parameters AS legacy ON legacy.key = stock.key " +
                        "WHERE stock.key GLOB 'skill.level_*'");
                    db.Execute("INSERT OR IGNORE INTO main.parameters " +
                        "SELECT stock.key, stock.section, stock.label, stock.unit, stock.kind, " +
                        "COALESCE(legacy.value, stock.value), stock.minimum, stock.maximum " +
                        "FROM stock_items.parameters AS stock LEFT JOIN main.parameters AS legacy ON legacy.key = 'skill.points_per_hit' " +
                        "WHERE stock.key = 'weapon.points_per_hit'");
                    db.Execute("DELETE FROM main.parameters WHERE key = 'skill.points_per_hit' OR key IN " +
                        "(SELECT key FROM balance.parameters WHERE key GLOB 'skill.level_*')");
                    db.Execute("COMMIT");
                }
                catch
                {
                    db.Execute("ROLLBACK");
                    throw;
                }
            }
        }

        public static void MigrateClothing(string path, string stockPath)
        {
            using (Sqlite db = new Sqlite(path, true))
            {
                db.Execute("ATTACH DATABASE ? AS stock", stockPath);
                db.Execute("INSERT OR IGNORE INTO main.parameters SELECT * FROM stock.parameters " +
                    "WHERE key GLOB 'item.shirt.*' OR key GLOB 'item.jeans.*' " +
                    "OR key GLOB 'item.tshirt.*' OR key GLOB 'item.hoodie.*' OR key GLOB 'item.sweater.*' OR key GLOB 'item.jacket.*' " +
                    "OR key GLOB 'item.cap.*' OR key GLOB 'item.beanie.*' OR key GLOB 'item.boots.*' " +
                    "OR key GLOB 'item.sneakers.*' OR key GLOB 'item.dress_shoes.*' " +
                    "OR key GLOB 'item.needle.*' OR key GLOB 'item.thread.*' OR key GLOB 'item.rags.*' OR key GLOB 'item.denim.*' " +
                    "OR key GLOB 'item.flashlight.*' OR key GLOB 'item.sheet.*' OR key GLOB 'item.battery.*' " +
                    "OR key GLOB 'item.log.*' OR key GLOB 'item.branch.*' OR key GLOB 'item.long_branch.*' " +
                    "OR key GLOB 'item.board.*' OR key GLOB 'item.handsaw.*' " +
                    "OR key GLOB 'item.scrap_wood.*' OR key GLOB 'item.nails.*' OR key GLOB 'item.glass.*' " +
                    "OR key GLOB 'item.door_hinge.*' OR key GLOB 'item.door_handle.*' " +
                    "OR key GLOB 'item.potato.*' OR key GLOB 'item.cabbage.*' OR key GLOB 'item.carrot.*' " +
                    "OR key GLOB 'item.tomato.*' OR key GLOB 'item.cucumber.*' OR key GLOB 'item.chicken.*' " +
                    "OR key GLOB 'item.apple.*' OR key GLOB 'item.pear.*' " +
                    "OR key GLOB 'item.pen.*' OR key GLOB 'item.pencil.*' " +
                    "OR key GLOB 'item.door_guide.*' OR key GLOB 'item.window_guide.*' " +
                    "OR key GLOB 'item.wood_door.*' OR key GLOB 'item.wood_window.*' " +
                    "OR key GLOB 'item.medical_alcohol.*' OR key GLOB 'item.book.*' OR key GLOB 'item.fiction.*' OR key GLOB 'item.comic.*' OR key GLOB 'item.vhs.*' " +
                    "OR key GLOB 'item.beef.*' OR key GLOB 'item.pork.*' OR key GLOB 'item.eggs.*' " +
                    "OR key GLOB 'item.beer.*' OR key GLOB 'item.wine.*' " +
                    "OR key GLOB 'item.bottle_opener.*' OR key GLOB 'item.corkscrew.*' OR key GLOB 'item.pot.*' " +
                    "OR key GLOB 'item.pan.*' OR key GLOB 'item.knife.*' OR key GLOB 'item.spoon.*' OR key GLOB 'item.fork.*' " +
                    "OR key GLOB 'item.pot_water.*' OR key GLOB 'item.boiled_*.*' OR key GLOB 'item.fried_*.*'");
                db.Execute("UPDATE main.parameters SET value = (SELECT value FROM stock.parameters WHERE key = 'item.branch.name') " +
                    "WHERE key = 'item.branch.name' AND value = ?", DataFiles.Json.Serialize("Ветка"));
            }
        }

        public static void MigrateCalendar(string path, string stockPath)
        {
            using (Sqlite db = new Sqlite(path, true))
            {
                db.Execute("ATTACH DATABASE ? AS stock", stockPath);
                db.Execute("BEGIN IMMEDIATE");
                try
                {
                    db.Execute("INSERT OR IGNORE INTO main.parameters SELECT * FROM stock.parameters " +
                        "WHERE key IN ('night.start_date', 'night.monthly_temperatures')");
                    db.Execute("DELETE FROM main.parameters WHERE key IN ('night.temperature_mean', 'night.temperature_amplitude')");
                    db.Execute("COMMIT");
                }
                catch
                {
                    db.Execute("ROLLBACK");
                    throw;
                }
            }
        }

        private void AddMissingParameters(string stockPath, string pattern)
        {
            Execute("ATTACH DATABASE ? AS stock", stockPath);
            Execute("INSERT OR IGNORE INTO main.parameters SELECT * FROM stock.parameters WHERE key GLOB ?", pattern);
            Execute("DETACH DATABASE stock");
        }

        public void Dispose()
        {
            if (database != IntPtr.Zero) sqlite3_close(database);
            database = IntPtr.Zero;
        }
    }

    internal static class DataFiles
    {
        public static readonly string[] Names = { "balance", "items", "world", "audio" };
        public static readonly string[] Titles = { "Баланс", "Предметы и оружие", "Карта", "Звук" };
        public static readonly JavaScriptSerializer Json = new JavaScriptSerializer();

        public static string PathFor(string directory, string name) { return Path.Combine(directory, name + ".sqlite"); }

        public static string Display(Parameter row)
        {
            return row.Kind == "text" ? (string)Json.DeserializeObject(row.Pending) : row.Pending;
        }

        public static string Encode(Parameter row, string text)
        {
            string value = text.Trim();
            if (row.Kind == "text")
            {
                if (value.Length == 0 || value.Length > 120) throw new FormatException("Введите название длиной от 1 до 120 символов.");
                return Json.Serialize(value);
            }
            if (row.Kind == "bool")
            {
                if (String.Equals(value, "true", StringComparison.OrdinalIgnoreCase) || String.Equals(value, "да", StringComparison.OrdinalIgnoreCase)) return "true";
                if (String.Equals(value, "false", StringComparison.OrdinalIgnoreCase) || String.Equals(value, "нет", StringComparison.OrdinalIgnoreCase)) return "false";
                throw new FormatException("Введите true или false.");
            }
            if (row.Kind == "json")
            {
                object candidate = Json.DeserializeObject(value);
                if (!SameShape(Json.DeserializeObject(row.Original), candidate, row.Key.StartsWith("audio.")))
                    throw new FormatException("Сохраните структуру исходных данных и используйте значения нужного типа.");
                return Json.Serialize(candidate);
            }
            double number;
            if (!Double.TryParse(value.Replace(',', '.'), NumberStyles.Float, CultureInfo.InvariantCulture, out number)
                || Double.IsNaN(number) || Double.IsInfinity(number) || (row.Kind == "int" && Math.Truncate(number) != number))
                throw new FormatException(row.Kind == "int" ? "Введите целое число." : "Введите число.");
            if (number < row.Minimum || number > row.Maximum)
                throw new FormatException(String.Format(CultureInfo.CurrentCulture, "Допустимый диапазон от {0} до {1}.", row.Minimum, row.Maximum));
            return row.Kind == "int" ? ((long)number).ToString(CultureInfo.InvariantCulture) : number.ToString("R", CultureInfo.InvariantCulture);
        }

        private static bool SameShape(object before, object after, bool variableLists)
        {
            object[] list = before as object[];
            if (list != null)
            {
                object[] next = after as object[];
                if (next == null || next.Length == 0 || (!variableLists && list.Length != next.Length)) return false;
                for (int i = 0; i < next.Length; i++)
                    if (!SameShape(list[variableLists ? Math.Min(i, list.Length - 1) : i], next[i], variableLists)) return false;
                return true;
            }
            var map = before as Dictionary<string, object>;
            if (map != null)
            {
                var next = after as Dictionary<string, object>;
                return next != null && map.Count == next.Count && map.All(entry => next.ContainsKey(entry.Key) && SameShape(entry.Value, next[entry.Key], variableLists));
            }
            if (before is string) return after is string && !String.IsNullOrWhiteSpace((string)after);
            if (before is bool) return after is bool;
            return after is int || after is long || after is double || after is decimal;
        }
    }

    internal static class Reader
    {
        public static int Main(string[] args)
        {
            try
            {
                if (args.Length == 2 && args[0] == "--migrate-items")
                {
                    Sqlite.ReadItems(DataFiles.PathFor(args[1], "items"));
                    return 0;
                }
                if (args.Length == 3 && args[0] == "--migrate-houses")
                {
                    Sqlite.MigrateHouses(args[1], args[2]);
                    return 0;
                }
                if (args.Length == 3 && args[0] == "--migrate-zombies")
                {
                    Sqlite.MigrateZombiePopulation(args[1], args[2]);
                    return 0;
                }
                if (args.Length == 3 && args[0] == "--migrate-display")
                {
                    Sqlite.MigrateDisplay(DataFiles.PathFor(args[1], "balance"), DataFiles.PathFor(args[2], "balance"));
                    return 0;
                }
                if (args.Length == 3 && args[0] == "--migrate-combat")
                {
                    Sqlite.MigrateCombat(args[1], args[2]);
                    return 0;
                }
                if (args.Length == 3 && args[0] == "--migrate-calendar")
                {
                    Sqlite.MigrateCalendar(DataFiles.PathFor(args[1], "balance"), DataFiles.PathFor(args[2], "balance"));
                    return 0;
                }
                if (args.Length == 3 && args[0] == "--migrate-balance-defaults")
                {
                    Sqlite.MigrateBalanceDefaults(DataFiles.PathFor(args[1], "balance"), DataFiles.PathFor(args[2], "balance"));
                    return 0;
                }
                if (args.Length == 3 && args[0] == "--migrate-clothing")
                {
                    Sqlite.MigrateClothing(DataFiles.PathFor(args[1], "items"), DataFiles.PathFor(args[2], "items"));
                    return 0;
                }
                if (args.Length == 3 && args[0] == "--migrate-skill-settings")
                {
                    Sqlite.MigrateSkillSettings(args[1], args[2]);
                    return 0;
                }
                if (args.Length != 3 || args[0] != "--read" || !DataFiles.Names.Contains(args[1])) return 2;
                string directory = args[2];
                List<Parameter> rows = Sqlite.Read(DataFiles.PathFor(directory, args[1]), args[1] == "world");
                string json = DataFiles.Json.Serialize(rows.ToDictionary(row => row.Key, row => new {
                    value = DataFiles.Json.DeserializeObject(row.Original), kind = row.Kind, low = row.Minimum, high = row.Maximum
                }));
                WriteJson(json);
                return 0;
            }
            catch (Exception error)
            {
                Console.Error.WriteLine(error.Message);
                return 1;
            }
        }

        private static void WriteJson(string json)
        {
            // Godot reads child process output using the Windows code page. Keep the JSON ASCII-safe.
            var escaped = new StringBuilder(json.Length);
            foreach (char character in json)
            {
                if (character <= '\u007f') escaped.Append(character);
                else escaped.Append("\\u").Append(((int)character).ToString("x4", CultureInfo.InvariantCulture));
            }
            byte[] bytes = Encoding.ASCII.GetBytes(escaped.ToString());
            using (Stream output = Console.OpenStandardOutput()) output.Write(bytes, 0, bytes.Length);
        }
    }

    internal sealed class EditorWindow : Form
    {
        private static readonly string[] ItemSections = { "Продукты", "Аксессуары", "Оружие", "Инструменты", "Канцелярия", "Медицина", "Книги", "Видеокассеты", "Одежда", "Швейные принадлежности", "Материалы" };
        private static readonly string[] ItemColumnOrder = { "name", "type", "grams", "loot_chance", "points_per_hit" };
        private readonly string directory = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "data");
        private readonly ComboBox database = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Width = 178 };
        private readonly TextBox search = new TextBox { Width = 260 };
        private readonly TabControl sections = new TabControl { Dock = DockStyle.Fill, Alignment = TabAlignment.Top };
        private readonly DataGridView grid = new DataGridView {
            Dock = DockStyle.Fill, RowHeadersVisible = false, AllowUserToAddRows = false,
            AllowUserToDeleteRows = false,
            BackgroundColor = Color.White, BorderStyle = BorderStyle.None, MultiSelect = false
        };
        private readonly Label status = new Label { Dock = DockStyle.Bottom, Height = 34, TextAlign = ContentAlignment.MiddleLeft };
        private readonly Button save = new Button { Text = "Сохранить", AutoSize = true };
        private List<Parameter> rows = new List<Parameter>();
        private int selected = -1;
        private bool changing;
        private bool rebuildingSections;

        public EditorWindow()
        {
            Text = "Прекрасный новый мир — редактор параметров";
            StartPosition = FormStartPosition.CenterScreen;
            MinimumSize = new Size(750, 430);
            Size = new Size(985, 655);
            Font = new Font("Segoe UI", 10);
            var bar = new FlowLayoutPanel { Dock = DockStyle.Top, Height = 47, Padding = new Padding(8), WrapContents = false };
            bar.Controls.Add(database);
            bar.Controls.Add(new Label { Text = "Поиск", AutoSize = true, Padding = new Padding(6, 5, 3, 0) });
            bar.Controls.Add(search);
            bar.Controls.Add(save);
            Controls.Add(sections);
            Controls.Add(status);
            Controls.Add(bar);
            database.Items.AddRange(DataFiles.Titles);
            database.SelectedIndexChanged += delegate { SwitchDatabase(); };
            search.TextChanged += delegate { ApplySearch(); };
            sections.Selecting += delegate(object sender, TabControlCancelEventArgs e) {
                if (!rebuildingSections) e.Cancel = !CommitGridEdit();
            };
            sections.SelectedIndexChanged += delegate {
                if (!rebuildingSections) ShowSelectedSection();
            };
            save.Click += delegate { SaveChanges(); };
            grid.CellValidating += ValidateCell;
            grid.CellEndEdit += delegate(object sender, DataGridViewCellEventArgs e) {
                Parameter parameter = CellParameter(e.ColumnIndex, e.RowIndex);
                if (parameter != null) grid[e.ColumnIndex, e.RowIndex].Value = DataFiles.Display(parameter);
            };
            grid.CellDoubleClick += EditJson;
            FormClosing += delegate(object sender, FormClosingEventArgs e) { e.Cancel = !LeaveDatabase(); };
            database.SelectedIndex = 0;
        }

        private string CurrentFile { get { return DataFiles.PathFor(directory, DataFiles.Names[selected]); } }
        private bool IsItemsDatabase { get { return DataFiles.Names[selected] == "items"; } }

        private void SwitchDatabase()
        {
            if (changing) return;
            int requested = database.SelectedIndex;
            if (!LeaveDatabase())
            {
                changing = true;
                database.SelectedIndex = selected;
                changing = false;
                return;
            }
            selected = requested;
            try
            {
                rows = IsItemsDatabase ? Sqlite.ReadItems(CurrentFile) : Sqlite.Read(CurrentFile);
                BuildSections();
                status.Text = Path.GetFileName(CurrentFile) + (IsItemsDatabase
                    ? "  ·  Вероятности предметов указываются в процентах."
                    : "  ·  Двойной щелчок по JSON открывает редактор.");
            }
            catch (Exception error)
            {
                rows.Clear();
                BuildSections();
                status.Text = "Ошибка чтения базы: " + error.Message;
            }
        }

        private void BuildSections()
        {
            rebuildingSections = true;
            try
            {
                grid.Parent = null;
                TabPage[] oldPages = sections.TabPages.Cast<TabPage>().ToArray();
                sections.TabPages.Clear();
                foreach (TabPage page in oldPages) page.Dispose();
                IEnumerable<string> available = rows.Select(row => row.Section).Distinct();
                if (IsItemsDatabase) available = ItemSections.Intersect(available).Concat(available.Except(ItemSections));
                foreach (string section in available)
                    sections.TabPages.Add(new TabPage(section) { Padding = new Padding(3) });
                if (sections.TabPages.Count > 0) sections.SelectedIndex = 0;
                SelectSearchSection(search.Text.Trim());
            }
            finally { rebuildingSections = false; }
            ShowSelectedSection();
        }

        private void ShowSelectedSection()
        {
            grid.Parent = sections.SelectedTab;
            RenderRows();
        }

        private void ApplySearch()
        {
            if (!CommitGridEdit()) return;
            if (!SelectSearchSection(search.Text.Trim())) RenderRows();
        }

        private bool SelectSearchSection(string term)
        {
            if (term.Length == 0 || sections.SelectedTab == null) return false;
            string selectedSection = sections.SelectedTab.Text;
            if (rows.Any(row => row.Section == selectedSection && MatchesSearch(row, term))) return false;
            Parameter match = rows.FirstOrDefault(row => MatchesSearch(row, term));
            if (match == null) return false;
            sections.SelectedTab = sections.TabPages.Cast<TabPage>().First(page => page.Text == match.Section);
            return true;
        }

        private static bool MatchesSearch(Parameter row, string term)
        {
            string name = row.Kind == "text" && ItemField(row) == "name" ? " " + DataFiles.Display(row) : "";
            return (row.Section + " " + row.Label + " " + row.Key + name).IndexOf(term, StringComparison.CurrentCultureIgnoreCase) >= 0;
        }

        private static string ItemField(Parameter parameter) { return parameter.Key.Substring(parameter.Key.LastIndexOf('.') + 1); }

        private void RenderRows()
        {
            if (sections.SelectedTab == null) return;
            string section = sections.SelectedTab.Text;
            string term = search.Text.Trim();
            grid.SuspendLayout();
            try
            {
                grid.Rows.Clear();
                grid.Columns.Clear();
                IEnumerable<Parameter> parameters = rows.Where(row => row.Section == section);
                if (IsItemsDatabase && ItemSections.Contains(section)) RenderItemTable(parameters, term);
                else RenderParameterTable(parameters, term);
            }
            finally { grid.ResumeLayout(); }
        }

        private void RenderParameterTable(IEnumerable<Parameter> parameters, string term)
        {
            grid.AutoSizeColumnsMode = DataGridViewAutoSizeColumnsMode.Fill;
            grid.Columns.Add(new DataGridViewTextBoxColumn { HeaderText = "Параметр", ReadOnly = true, FillWeight = 43 });
            grid.Columns.Add(new DataGridViewTextBoxColumn { HeaderText = "Значение", FillWeight = 46 });
            grid.Columns.Add(new DataGridViewTextBoxColumn { HeaderText = "Ед.", ReadOnly = true, FillWeight = 11 });
            foreach (Parameter parameter in parameters.Where(row => MatchesSearch(row, term)))
            {
                int index = grid.Rows.Add(parameter.Label, DataFiles.Display(parameter), parameter.Unit);
                grid.Rows[index].Cells[0].ToolTipText = parameter.Key;
                grid.Rows[index].Cells[1].Tag = parameter;
            }
        }

        private void RenderItemTable(IEnumerable<Parameter> parameters, string term)
        {
            grid.AutoSizeColumnsMode = DataGridViewAutoSizeColumnsMode.None;
            var fields = parameters.GroupBy(ItemField).OrderBy(field =>
            {
                int order = Array.IndexOf(ItemColumnOrder, field.Key);
                return order < 0 ? ItemColumnOrder.Length : order;
            });
            foreach (var field in fields)
            {
                Parameter parameter = field.First();
                string header = ItemHeader(parameter);
                int width = TextRenderer.MeasureText(header, grid.Font).Width + 22;
                string tooltip = parameter.Label;
                if (field.Key == "loot_chance")
                    tooltip = parameter.Section == "Аксессуары"
                        ? "Шанс получить аксессуар после его выбора системой добычи. 0% отключает выпадение."
                        : parameter.Section == "Одежда" ? "Шанс появления новой одежды в шкафу. Для кроссовок и туфель — шанс появления на зомби после выбора пары."
                        : "Вероятность появления предмета в предназначенном для него контейнере.";
                grid.Columns.Add(new DataGridViewTextBoxColumn {
                    Name = field.Key, HeaderText = header, ToolTipText = tooltip,
                    Width = field.Key == "name" ? 195 : Math.Max(86, width), Frozen = field.Key == "name",
                    SortMode = DataGridViewColumnSortMode.NotSortable
                });
            }
            foreach (var item in parameters.GroupBy(row => row.Key.Substring(0, row.Key.LastIndexOf('.'))))
            {
                if (!item.Any(parameter => MatchesSearch(parameter, term))) continue;
                DataGridViewRow row = grid.Rows[grid.Rows.Add()];
                foreach (Parameter parameter in item)
                {
                    DataGridViewCell cell = row.Cells[ItemField(parameter)];
                    cell.Value = DataFiles.Display(parameter);
                    cell.Tag = parameter;
                }
                foreach (DataGridViewCell cell in row.Cells) cell.ReadOnly = cell.Tag == null;
            }
        }

        private static string ItemHeader(Parameter parameter)
        {
            string label = parameter.Label;
            switch (ItemField(parameter))
            {
                case "name": label = "Название"; break;
                case "grams": label = "Вес"; break;
                case "food": label = "Голод"; break;
                case "water": label = "Жажда"; break;
                case "requires_knife": label = "Нужен нож"; break;
                case "loot_min": label = "Стопка от"; break;
                case "loot_max": label = "Стопка до"; break;
                case "stomp_bonus": label = "Урон ногой"; break;
            }
            return parameter.Unit.Length == 0 ? label : label + ", " + parameter.Unit;
        }

        private Parameter CellParameter(int column, int row)
        {
            return column < 0 || row < 0 ? null : grid[column, row].Tag as Parameter;
        }

        private void ValidateCell(object sender, DataGridViewCellValidatingEventArgs e)
        {
            Parameter parameter = CellParameter(e.ColumnIndex, e.RowIndex);
            if (parameter != null) e.Cancel = !UpdateValue(parameter, Convert.ToString(e.FormattedValue));
        }

        private bool CommitGridEdit()
        {
            if (grid.IsCurrentCellInEditMode)
            {
                Parameter parameter = grid.CurrentCell.Tag as Parameter;
                if (parameter != null && !UpdateValue(parameter, grid.EditingControl.Text)) return false;
            }
            return grid.EndEdit();
        }

        private bool UpdateValue(Parameter row, string input)
        {
            if (input == DataFiles.Display(row)) return true;
            try
            {
                row.Pending = DataFiles.Encode(row, input);
                status.Text = "Изменения ещё не сохранены.";
                return true;
            }
            catch (Exception error)
            {
                status.Text = error.Message;
                return false;
            }
        }

        private void EditJson(object sender, DataGridViewCellEventArgs e)
        {
            Parameter row = CellParameter(e.ColumnIndex, e.RowIndex);
            if (row == null || row.Kind != "json") return;
            grid.CancelEdit();
            using (Form dialog = new Form { Text = row.Label, StartPosition = FormStartPosition.CenterParent, Size = new Size(690, 430) })
            {
                TextBox input = new TextBox { Multiline = true, ScrollBars = ScrollBars.Both, Dock = DockStyle.Fill, Text = row.Pending, Font = new Font("Consolas", 11) };
                Button apply = new Button { Dock = DockStyle.Bottom, Text = "Применить", Height = 38 };
                dialog.Controls.Add(input);
                dialog.Controls.Add(apply);
                apply.Click += delegate {
                    try { row.Pending = DataFiles.Encode(row, input.Text); dialog.DialogResult = DialogResult.OK; }
                    catch (Exception error) { MessageBox.Show(dialog, error.Message, "Проверьте значение"); }
                };
                if (dialog.ShowDialog(this) == DialogResult.OK) RenderRows();
            }
        }

        private bool SaveChanges()
        {
            if (!CommitGridEdit()) return false;
            Parameter[] edits = rows.Where(row => row.Changed).ToArray();
            try
            {
                if (edits.Length > 0) Sqlite.Save(CurrentFile, edits);
                foreach (Parameter row in edits) row.Original = row.Pending;
                status.Text = "Сохранено. Игра прочитает параметры при следующем запуске.";
                return true;
            }
            catch (Exception error)
            {
                status.Text = "Ошибка сохранения: " + error.Message;
                return false;
            }
        }

        private bool LeaveDatabase()
        {
            if (!CommitGridEdit()) return false;
            if (!rows.Any(row => row.Changed)) return true;
            DialogResult decision = MessageBox.Show(this, "Сохранить изменения в текущей базе?", "Параметры", MessageBoxButtons.YesNoCancel);
            return decision == DialogResult.No || (decision == DialogResult.Yes && SaveChanges());
        }
    }

    internal static class Editor
    {
        [STAThread]
        public static void Main()
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.Run(new EditorWindow());
        }
    }
}
