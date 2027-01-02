using System;
using System.IO;
using System.Text;
using System.Security.Cryptography;
using UnityEngine;

namespace EverLife.Foundation
{
    // Separate from the technical slot. The digest covers the exact serialized body.
    public sealed class LifeStore
    {
        readonly string file;
        [Serializable] sealed class Record { public string body, digest; }
        public LifeStore(string folder) { file=Path.Combine(folder,"life-v1.json"); }
        public bool Exists => File.Exists(file) || File.Exists(file+".bak");
        static string Digest(string body)
        {
            using (var h=SHA256.Create()) return Convert.ToBase64String(h.ComputeHash(Encoding.UTF8.GetBytes(body)));
        }
        static bool TryRead(string path,out HouseholdSnapshot data) => TryRead(path,out data,out _);
        static bool TryRead(string path,out HouseholdSnapshot data,out int sourceSchema)
        {
            data=null; sourceSchema=0;
            try
            {
                if (!File.Exists(path) || new FileInfo(path).Length>32768) return false;
                var r=JsonUtility.FromJson<Record>(File.ReadAllText(path));
                if (r==null || string.IsNullOrEmpty(r.body) || Digest(r.body)!=r.digest) return false;
                var candidate=JsonUtility.FromJson<LifeSnapshot>(r.body);
                if (candidate==null) return false;
                var family=candidate.schema>=4 ? JsonUtility.FromJson<HouseholdSnapshot>(r.body) :
                    HouseholdSnapshot.FromLegacy(candidate);
                if (family==null || !family.Valid()) return false;
                sourceSchema=candidate.schema;
                data=family; return true;
            }
            catch(Exception e) when (e is IOException || e is UnauthorizedAccessException ||
                e is ArgumentException || e is InvalidOperationException) { return false; }
        }
        public bool Load(out LifeSnapshot data, out bool recovered)
        {
            bool ok=LoadFamily(out var family,out recovered);
            data=ok ? family.members[0] : null;
            return ok;
        }
        public bool LoadFamily(out HouseholdSnapshot data,out bool recovered)
        {
            recovered=false;
            if (TryRead(file,out data)) return true;
            recovered=TryRead(file+".bak",out data);
            return recovered;
        }
        public bool Save(LifeSnapshot data,out string error)
        {
            return Write(data,data!=null && data.Valid(),out error);
        }
        public bool SaveFamily(HouseholdSnapshot data,out string error)
        {
            return Write(data,data!=null && data.Valid(),out error);
        }
        bool Write(object data,bool valid,out string error)
        {
            error=null;
            if(!valid) { error="Некорректное состояние."; return false; }
            string temp=file+".tmp";
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(file));
                string json=JsonUtility.ToJson(data);
                byte[] bytes=Encoding.UTF8.GetBytes(JsonUtility.ToJson(new Record {body=json,digest=Digest(json)}));
                using (var stream=new FileStream(temp,FileMode.Create,FileAccess.Write,FileShare.None))
                { stream.Write(bytes,0,bytes.Length); stream.Flush(true); }
                if (!TryRead(temp,out _)) { error="Проверка записи не прошла."; return false; }
                if (data is HouseholdSnapshot)
                {
                    // Independent of the rotating recovery slot. Keep the last readable pre-migration save.
                    string source=TryRead(file,out _,out int sourceSchema) ? file : file+".bak";
                    if (source!=file) TryRead(source,out _,out sourceSchema);
                    string archive=file+(sourceSchema==8 ? ".pre-toddler" : sourceSchema==7 ? ".pre-nursery" : sourceSchema==6 ? ".pre-alice" : sourceSchema==5 ? ".pre-family" : sourceSchema==4 ? ".pre-relationships" : ".pre-household");
                    if (sourceSchema>0 && sourceSchema<9 && !File.Exists(archive))
                    {
                        File.Copy(source,archive+".tmp",true);
                        if (!TryRead(archive+".tmp",out _)) { error="Ошибка копирования старого слота."; return false; }
                        File.Move(archive+".tmp",archive);
                    }
                }
                if (!File.Exists(file)) File.Move(temp,file);
                else File.Replace(temp,file,TryRead(file,out _) ? file+".bak" : null);
                return true;
            }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException ||
                e is NotSupportedException || e is ArgumentException)
            { error=e.Message; return false; }
            finally
            {
                try { if (File.Exists(temp)) File.Delete(temp); }
                catch(IOException) {} catch(UnauthorizedAccessException) {}
            }
        }
    }
}
