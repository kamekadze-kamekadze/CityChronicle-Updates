using System;
using System.Collections.Generic;

namespace EverLife.Foundation
{
    public enum RelativeKind { Mother, Father, Son, Daughter, Brother, Sister, SharedParent }

    [Serializable]
    public struct FamilyPerson
    {
        public string name;
        public bool female;
        // Parent references use index + 1. Zero is an unknown parent.
        public int first, second;
        public bool HasParent(int id) => id>=0 && (first==id+1 || second==id+1);
    }

    // Stable slots 0 and 1 belong to the two simulated adults. Other slots are
    // genealogy entries only. Partners are not ancestors of each other.
    public sealed class FamilyTree
    {
        public const int Limit=24;
        public const string FirstName="Алиса", SecondName="Саша";
        static readonly string[] Male={"Алекс",SecondName,"Лев","Илья","Артём","Денис","Марк","Семён",
            "Максим","Кирилл","Иван","Павел","Артур","Егор","Олег","Давид","Никита","Глеб",
            "Антон","Михаил","Роман","Тимур","Матвей","Елисей"};
        static readonly string[] Female={FirstName,"Вера","Анна","Мира","София","Дарья","Яна","Лиза",
            "Полина","Мария","Зоя","Ева","Влада","Алёна","Ольга","Майя","Диана","Нина",
            "Ирина","Елена","Лилия","Света","Арина","Вика"};
        readonly List<FamilyPerson> people=new List<FamilyPerson>(Limit);
        public int Count => people.Count;
        public FamilyPerson this[int id] => people[id];
        public FamilyTree()
        {
            people.Add(new FamilyPerson { name=FirstName, female=true });
            people.Add(new FamilyPerson { name=Male[1] });
        }
        public FamilyPerson[] Snapshot() => people.ToArray();
        internal void Restore(FamilyPerson[] records,bool legacy=false)
        {
            people.Clear(); people.AddRange(records);
            if (legacy)
            {
                // Work on a value copy. Stable person indices carry every relationship.
                var first=people[0];
                first.name=FirstName;
                first.female=true;
                people[0]=first;
            }
        }

        static bool Visit(FamilyPerson[] records,int i,byte[] seen)
        {
            if (seen[i]!=0) return seen[i]==2;
            seen[i]=1;
            var p=records[i];
            if (p.first>0 && !Visit(records,p.first-1,seen)) return false;
            if (p.second>0 && !Visit(records,p.second-1,seen)) return false;
            seen[i]=2;
            return true;
        }

        static bool IdentityMatches(int i,FamilyPerson person,bool legacy)
        {
            if (i==0) return legacy ? !person.female && person.name==Male[0] :
                person.female && person.name==FirstName;
            if (i==1) return !person.female && person.name==SecondName;
            // Keep the original name of an existing relative at index 2.
            if (i==2 && person.female && (legacy || person.name==FirstName))
                return person.name==FirstName;
            return person.name==(person.female ? Female[i] : Male[i]);
        }

        public static bool Valid(FamilyPerson[] records,RelationshipSnapshot bond,bool legacy=false)
        {
            if (records==null || records.Length<2 || records.Length>Limit || bond==null || !bond.Valid()) return false;
            for (int i=0;i<records.Length;i++)
            {
                var p=records[i];
                if (!IdentityMatches(i,p,legacy) ||
                    (uint)p.first>records.Length || (uint)p.second>records.Length ||
                    (p.second!=0 && (p.first==0 || p.first==p.second))) return false;
            }
            var seen=new byte[records.Length];
            for (int i=0;i<records.Length;i++) if (!Visit(records,i,seen)) return false;
            var tree=new FamilyTree();
            tree.Restore(records);
            for (int i=0;i<tree.Count;i++)
            {
                var p=tree[i];
                if (p.second>0 && tree.Related(p.first-1,p.second-1)) return false;
            }
            return !tree.Related(0,1) || (!bond.hadPartner && !bond.couple && bond.weddings==0 &&
                bond.romance[0]==0 && bond.romance[1]==0);
        }

        int Ancestors(int id,int mask)
        {
            if (id<0 || (mask & (1<<id))!=0) return mask;
            var p=people[id];
            mask=Ancestors(p.first-1,mask | (1<<id));
            return Ancestors(p.second-1,mask);
        }
        public bool Related(int a,int b) => (Ancestors(a,0) & Ancestors(b,0))!=0;
        public bool Siblings(int a,int b)
        {
            var p=people[a];
            return a!=b && (people[b].HasParent(p.first-1) || people[b].HasParent(p.second-1));
        }

        internal bool CanAdd(int id,RelativeKind kind,Relationships bond)
        {
            if ((uint)id>=Count || Count>=Limit) return false;
            var p=people[id];
            switch(kind)
            {
                case RelativeKind.Mother:
                case RelativeKind.Father:
                    return p.second==0 && (p.first==0 || people[p.first-1].female!=(kind==RelativeKind.Mother));
                case RelativeKind.Brother:
                case RelativeKind.Sister: return p.first!=0 || Count+2<=Limit;
                case RelativeKind.Son:
                case RelativeKind.Daughter: return true;
                case RelativeKind.SharedParent:
                    return id<2 && !bond.HadPartner && !bond.Couple &&
                        bond.Romance(0)==0 && bond.Romance(1)==0 &&
                        people[0].first==0 && people[1].first==0 && !Related(0,1);
                default: return false;
            }
        }

        internal int AddNewborn(bool daughter)
        {
            if (Count>=Limit || Related(0,1)) throw new InvalidOperationException("No valid newborn slot");
            return Append(daughter,1,2);
        }

        int Append(bool female,int first=0,int second=0)
        {
            int id=Count;
            people.Add(new FamilyPerson { name=female ? Female[id] : Male[id],
                female=female, first=first, second=second });
            return id;
        }
        void LinkParent(int child,int parent)
        {
            var p=people[child];
            if (p.first==0) p.first=parent+1;
            else p.second=parent+1;
            people[child]=p;
        }
        internal int Add(int id,RelativeKind kind,Relationships bond)
        {
            if (!CanAdd(id,kind,bond)) return -1;
            switch(kind)
            {
                case RelativeKind.SharedParent:
                    int shared=Append(true);
                    LinkParent(0,shared); LinkParent(1,shared);
                    return shared;
                case RelativeKind.Mother:
                case RelativeKind.Father:
                    int parent=Append(kind==RelativeKind.Mother);
                    LinkParent(id,parent);
                    return parent;
                case RelativeKind.Brother:
                case RelativeKind.Sister:
                    if (people[id].first==0) LinkParent(id,Append(true));
                    return Append(kind==RelativeKind.Sister,people[id].first,people[id].second);
                default:
                    int other=id<2 && bond.Married ? 2-id : 0;
                    return Append(kind==RelativeKind.Daughter,id+1,other);
            }
        }
    }
}
