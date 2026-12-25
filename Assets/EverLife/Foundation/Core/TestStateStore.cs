using System;
using System.Globalization;
using System.IO;
using System.Security.Cryptography;
using System.Text;
using UnityEngine;

namespace EverLife.Foundation
{
    /// <summary>Foundation-only slot. The previous verified payload is retained on replacement.</summary>
    public sealed class TestStateStore
    {
        public const int SchemaVersion = 1;
        private readonly string primary;
        private readonly string backup;

        [Serializable]
        private sealed class Payload
        {
            public int schemaVersion;
            public int value;
            public string checksum;
        }

        public TestStateStore(string directory)
        {
            primary = Path.Combine(directory, "foundation-state.json");
            backup = primary + ".bak";
        }

        public bool HasData => File.Exists(primary) || File.Exists(backup);

        public bool Save(int value, out string error)
        {
            string temp = primary + ".tmp";
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(primary));
                var payload = new Payload
                {
                    schemaVersion = SchemaVersion, value = value, checksum = Checksum(value)
                };
                byte[] bytes = Encoding.UTF8.GetBytes(JsonUtility.ToJson(payload, true));
                using (var stream = new FileStream(temp, FileMode.Create, FileAccess.Write, FileShare.None))
                {
                    stream.Write(bytes, 0, bytes.Length);
                    stream.Flush(true);
                }

                if (!File.Exists(primary))
                    File.Move(temp, primary);
                else
                {
                    // Never replace a healthy backup with a corrupt primary.
                    bool validPrimary = TryRead(primary, out _);
                    File.Replace(temp, primary, validPrimary ? backup : null);
                }
                error = null;
                return true;
            }
            catch (Exception ex) when (ex is IOException || ex is UnauthorizedAccessException ||
                                       ex is NotSupportedException || ex is ArgumentException)
            {
                error = ex.GetType().Name + ": " + ex.Message;
                return false;
            }
            finally
            {
                try { if (File.Exists(temp)) File.Delete(temp); }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
            }
        }

        public bool Load(out int value, out bool recovered, out string error)
        {
            recovered = false;
            if (TryRead(primary, out value))
            {
                error = null;
                return true;
            }
            if (TryRead(backup, out value))
            {
                recovered = true;
                error = null;
                return true;
            }
            error = HasData ? "Нет корректной копии (схема или контрольная сумма)." : "Сохранение отсутствует.";
            return false;
        }

        private static bool TryRead(string path, out int value)
        {
            value = 0;
            try
            {
                if (!File.Exists(path)) return false;
                // This fixed-size technical record must never grow into an unbounded input.
                if (new FileInfo(path).Length > 4096) return false;
                var payload = JsonUtility.FromJson<Payload>(File.ReadAllText(path));
                if (payload == null || payload.schemaVersion != SchemaVersion ||
                    !string.Equals(payload.checksum, Checksum(payload.value), StringComparison.Ordinal))
                    return false;
                value = payload.value;
                return true;
            }
            catch (Exception ex) when (ex is IOException || ex is UnauthorizedAccessException ||
                                       ex is ArgumentException || ex is InvalidOperationException)
            {
                return false;
            }
        }

        private static string Checksum(int value)
        {
            string canonical = SchemaVersion.ToString(CultureInfo.InvariantCulture) + ":" +
                               value.ToString(CultureInfo.InvariantCulture);
            using (var sha = SHA256.Create())
                return BitConverter.ToString(sha.ComputeHash(Encoding.UTF8.GetBytes(canonical))).Replace("-", "");
        }
    }
}
