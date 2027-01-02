using System;
using System.Collections.Generic;
using System.IO;
using UnityEngine;
using UnityEngine.UI;

namespace EverLife.Foundation
{
    public sealed partial class TechnicalLab
    {
        private static readonly Vector2 CribPoint=new Vector2(1.25f,3.5f);
        private static readonly Bounds CribBounds=new Bounds(new Vector3(1.42f,.87f,4.27f),new Vector3(1.12f,1f,.65f));
        private static readonly string[] BabyLabels={"Сытость","Гигиена","Чистая одежда","Внимание","Энергия"};
        private static readonly string[] CareLabels={"Покормить","Искупать","Переодеть","Поиграть","Уложить"};
        private RectTransform nurseryCard;
        private Text nurseryCaption;
        private Button nurseryButton;
        private Transform babyModel, maternityTop;
        private float nextCareCheck;
        private bool trialPregnancy;
        private int trialBirths;
        private double trialEnergy;

        private void CreateBaby(Transform room)
        {
            babyModel=new GameObject("Sleeping basket").transform;
            babyModel.SetParent(room,false);
            var groups=new Dictionary<string,LotBatch>();
            LotBatch Part(string name,Color color)
            {
                var group=new LotBatch(ColoredMaterial(baseMaterial,color),true);
                groups.Add(name,group);
                return group;
            }
            var face=Part("Baby skin",new Color(.85f,.60f,.43f));
            var cotton=Part("Mint cotton",new Color(.32f,.74f,.68f));
            var trim=Part("Bonnet and socks",new Color(.98f,.85f,.59f));
            face.Ellipsoid(new Vector3(-.21f,.04f,0),new Vector3(.105f,.103f,.111f));
            trim.Ellipsoid(new Vector3(-.255f,.025f,0),new Vector3(.09f,.115f,.119f));
            cotton.Ellipsoid(new Vector3(.02f,0,0),new Vector3(.17f,.1f,.12f));
            foreach(int s in new[]{-1,1})
            {
                cotton.Ellipsoid(new Vector3(-.03f,.025f,.126f*s),new Vector3(.09f,.044f,.044f));
                face.Ellipsoid(new Vector3(-.119f,.05f,.135f*s),Vector3.one*.038f);
                cotton.Ellipsoid(new Vector3(.20f,0,.055f*s),new Vector3(.112f,.063f,.057f));
                trim.Ellipsoid(new Vector3(.294f,.023f,.055f*s),new Vector3(.045f,.068f,.048f));
            }
            EmitLotBatches(babyModel,groups);
            babyModel.localPosition=new Vector3(1.42f,1.005f,4.27f);
            babyModel.gameObject.SetActive(false);
        }

        private void SyncNursery()
        {
            var b=home.Baby;
            if (maternityTop==null) maternityTop=actors[0].hips.Find("Jacket");
            float size=b.Trimester*.046f;
            maternityTop.localScale=new Vector3(1,1,1+size*3.6f);
            maternityTop.localPosition=Vector3.forward*size*.61f;
            babyModel.gameObject.SetActive(b.Born);
            if (!b.Born) babyModel.localRotation=Quaternion.identity;
            if (nurseryButton==null) return;
            bool urgent=b.Born && b.Need(b.Priority)<25;
            nurseryButton.image.color=urgent ? Rose : Jade;
            nurseryCaption.text=b.Expecting ? "Беременность · "+b.Trimester+"/3" :
                !b.Born ? "Детская" : home.Tree[b.Child].name+(urgent ? " · Нужна помощь" : b.SleepLeft>0 ? " · Спит" : " · Уход");
        }

        private void OpenNursery()
        {
            if (toolsVisible || measuringResident || wheel.gameObject.activeSelf) return;
            socialPanel.gameObject.SetActive(true);
            socialCard.gameObject.SetActive(false);
            familyCard.gameObject.SetActive(false);
            BlockGesture();
            DrawNursery(false);
        }

        private void DrawNursery(bool confirm)
        {
            if (nurseryCard!=null)
            {
                nurseryCard.gameObject.SetActive(false);
                Destroy(nurseryCard.gameObject);
            }
            var card=nurseryCard=Panel(socialPanel,new Vector2(.16f,.12f),new Vector2(.84f,.88f));
            var surface=card.GetComponent<Image>();
            surface.raycastTarget=true; surface.color=new Color(.97f,.98f,.98f);
            var b=home.Baby;
            string title=b.Born ? home.Tree[b.Child].name+"  ·  Младенец" : b.Expecting ? "Алиса ждёт ребёнка" : "Детская";
            Label(card,new Vector2(.045f,.825f),new Vector2(.64f,.98f),32,TextAnchor.MiddleLeft).text=title;
            LifeButton(card,"К игре",.755f,.845f,.2f,.115f,CloseSocial,out _);
            void Note(float from,float to,string line,int size=23)
            {
                Label(card,new Vector2(.047f,from),new Vector2(.955f,to),size,TextAnchor.MiddleLeft).text=line;
            }
            if (!b.Born)
            {
                if (b.Expecting)
                {
                    int left=(int)Math.Ceiling(b.Remaining);
                    Note(.59f,.78f,$"Триместр {b.Trimester} из 3    ·    До родов {left/60} ч {left%60} мин",30);
                    for(int i=0;i<3;i++)
                    {
                        float x=.05f+i*.305f;
                        var rail=Panel(card,new Vector2(x,.51f),new Vector2(x+.29f,.55f));
                        rail.GetComponent<Image>().color=new Color(.80f,.87f,.88f);
                        float fill=Mathf.Clamp01(3-(float)b.Remaining/1440-i);
                        Panel(rail,Vector2.zero,new Vector2(fill,1)).GetComponent<Image>().color=Jade;
                    }
                    Note(.22f,.47f,"Алиса быстрее устаёт и чаще хочет есть. Кроватка уже в спальне. Роды пройдут дома автоматически.");
                    Note(.05f,.19f,"Закрой окно и сними паузу, чтобы время шло.",20);
                    return;
                }
                Note(.59f,.78f,confirm ? "Начать беременность Алисы?" : "Алиса и Саша  ·  Планирование семьи",29);
                Note(.36f,.59f,"Беременность длится три игровых дня. После рождения малыш появится в кроватке и в семейном древе обоих родителей.");
                string reason=home.Talking ? "Сначала заверши встречу." : home.Bond.Relatives ? "У родственников не может быть общего ребёнка." :
                    !home.Bond.Couple ? "Сначала выбери «Стать парой» в отношениях." :
                    home.Bond.Conflict ? "Сначала помиритесь." : "В семейном древе нет свободного места.";
                if (!home.CanExpect) Note(.07f,.29f,reason);
                else if (confirm)
                {
                    LifeButton(card,"Подтвердить",.05f,.085f,.42f,.16f,ConfirmBaby,out _).image.color=Jade;
                    LifeButton(card,"Отмена",.5f,.085f,.30f,.16f,()=>DrawNursery(false),out _);
                }
                else LifeButton(card,"Запланировать ребёнка",.05f,.085f,.52f,.16f,()=>DrawNursery(true),out _).image.color=Jade;
                return;
            }
            string info=b.Parent>=0 ? Names[b.Parent]+" · "+CareLabels[(int)b.Task]+" · отмена в очереди" :
                home.Talking ? "Сначала заверши встречу." :
                life.Count>0 && !life.IsAutomatic ? "Заверши или отмени ручную команду." :
                Names[home.Selected]+(b.SleepLeft>0 ? " · Сон ещё "+Math.Ceiling(b.SleepLeft)+" мин. Еда и смена одежды разбудят малыша." :
                " · Сейчас важнее всего — "+BabyLabels[b.Priority].ToLowerInvariant());
            Note(.706f,.825f,info,21);
            for(int i=0;i<5;i++)
            {
                int k=i;
                float y=.572f-i*.129f;
                float v=(float)b.Need(i);
                Label(card,new Vector2(.05f,y),new Vector2(.345f,y+.11f),21,TextAnchor.MiddleLeft).text=BabyLabels[i]+"  "+Mathf.RoundToInt(v)+"%";
                var rail=Panel(card,new Vector2(.35f,y+.04f),new Vector2(.635f,y+.074f));
                rail.GetComponent<Image>().color=new Color(.80f,.87f,.88f);
                Panel(rail,Vector2.zero,new Vector2(v*.01f,1)).GetComponent<Image>().color=v<25 ? Rose : Jade;
                var btn=LifeButton(card,CareLabels[i],.67f,y,.28f,.11f,()=>ChooseCare(k),out _);
                btn.image.color=Jade;
                btn.interactable=home.CanCare(home.Selected,(BabyCare)i);
            }
        }

        private void ConfirmBaby()
        {
            if (!SocialOpen || nurseryCard==null || !nurseryCard.gameObject.activeSelf ||
                !home.PlanBaby(UnityEngine.Random.value<.5f)) return;
            CloseSocial(); lifeDirty=true; SyncNursery(); SaveLife(false);
            SetStatus("Алиса ждёт ребёнка. Срок и подсказки — в детской.");
        }

        private void ChooseCare(int k)
        {
            if (!SocialOpen || nurseryCard==null || !nurseryCard.gameObject.activeSelf || (uint)k>=5) return;
            CloseSocial();
            if (!StartCare(home.Selected,(BabyCare)k)) { SetStatus("Не удалось начать уход. Проверь очередь и путь."); return; }
            if (!inside) SetInterior(true);
            SetStatus(Names[home.Selected]+" · "+CareLabels[k]+(home.Rate==0 ? " · Сними паузу." : " · Для отмены нажми на очередь."));
            RefreshLifeHud();
        }

        private bool StartCare(int index,BabyCare task)
        {
            var a=actors[index];
            if (!home.CanCare(index,task)) return false;
            if (!navigation.TryRoute(a.residentPosition,CribPoint,routeScratch)) { routeFailures++; return false; }
            if (!home.BeginCare(index,task)) return false;
            a.Stop(); ClearPose(a);
            a.residentRoute.AddRange(routeScratch);
            // Give the other parent room when they take over at the cot.
            var other=actors[1-index];
            if (!other.Moving && home[1-index].Count==0 && !home[1-index].Napping &&
                (other.residentPosition-CribPoint).sqrMagnitude<.16f)
                Route(other,new Vector2(1.25f,2.5f));
            return true;
        }

        private void StopCare()
        {
            home.Baby.Cancel(); active.Stop(); ClearPose(active);
            life.ManualWalk(); lifeDirty=true; RefreshLifeHud();
        }

        private void PlanCare()
        {
            var b=home.Baby;
            if (b.Parent>=0 || home.Talking) return;
            if (measuringResident)
            {
                // Script Sasha's five visits only after both adults have used the fridge.
                if (b.Completed<5 && home[1].Minutes>=710 && home[1].Count==0 && !actors[1].Moving)
                    StartCare(1,(BabyCare)b.Completed);
                return;
            }
            if (Time.unscaledTime<nextCareCheck) return;
            nextCareCheck=Time.unscaledTime+1;
            for (int n=0;n<2;n++)
            {
                int i=n==0 ? 1-home.Selected : home.Selected;
                var p=home[i];
                if (p.Count!=0 || actors[i].Moving || p.Napping || p.MinutesOnHold>0 || p.FocusNeed>=0 ||
                    p.Autonomy==AutonomyLevel.Off) continue;
                double threshold=p.Autonomy==AutonomyLevel.Full ? 45 : p.Autonomy==AutonomyLevel.Medium ? 30 : 15;
                int choice=-1;
                for(int k=0;k<5;k++)
                    if (b.Need(k)<threshold && b.Available((BabyCare)k))
                    { choice=k; threshold=b.Need(k); }
                if (choice>=0 && StartCare(i,(BabyCare)choice))
                {
                    SetStatus(Names[i]+" · "+CareLabels[choice]+" · Автономия");
                    return;
                }
            }
        }

        private void TickNursery(double delta)
        {
            var b=home.Baby;
            int stage=b.Trimester;
            if (home.AdvanceNursery(delta))
            {
                SyncNursery();
                if (measuringResident) trialBirths++;
                else
                {
                    lifeDirty=true;
                    var child=home.Tree[b.Child];
                    SetStatus((child.female ? "Родилась девочка · " : "Родился мальчик · ")+child.name+"! Загляни в детскую.");
                    SaveLife(false);
                }
            }
            else if (stage!=b.Trimester) SyncNursery();
            if (!b.Born) return;
            int i=b.Parent;
            float wave=Mathf.Sin((float)(home[0].Minutes*2));
            babyModel.localRotation=Quaternion.Euler(0,0,(b.SleepLeft>0 ? .4f : 2f)*wave);
            if (i<0) return;
            var a=actors[i];
            if (a.Moving) return;
            if ((a.residentPosition-CribPoint).sqrMagnitude>.00001f)
            {
                routeFailures++; b.Cancel(); ClearPose(a);
                if (!measuringResident) SetStatus("Подойди к кроватке ещё раз.");
                return;
            }
            a.resident.rotation=Quaternion.LookRotation(new Vector3(.17f,0,.77f));
            float swing=b.Task==BabyCare.Play ? 27f : b.Task==BabyCare.Sleep ? 6f : 12f;
            float left=-46f+swing*wave, right=-46f-swing*wave;
            switch(b.Task)
            {
                case BabyCare.Feed: left=-55f+3f*wave; right=-31f; break;
                case BabyCare.Bathe: right=left; break;
                case BabyCare.Change: left=-34f; right=-52f+18f*wave; break;
                case BabyCare.Play: left-=35f; right-=35f; break;
                case BabyCare.Sleep: right=left; break;
            }
            a.hips.localRotation=Quaternion.Euler(19f,0,0);
            a.rightArm.localRotation=Quaternion.Euler(right,0,0);
            a.leftArm.localRotation=Quaternion.Euler(left,0,0);
            if (!b.Work(delta,true)) return;
            if (measuringResident && b.Task==BabyCare.Sleep) trialEnergy=b.Need(4);
            ClearPose(a);
            if (!measuringResident)
            {
                SetStatus(Names[i]+" · "+CareLabels[(int)b.Task]+" · Готово");
                RefreshLifeHud();
            }
        }

        private void StartTrialPregnancy()
        {
            if (!home.PlanBaby(true)) return;
            // Jump only the temporary family's pregnancy timer. The benchmark clock stays at x5.
            var b=home.Baby;
            if (b.Trimester!=1) return;
            home.AdvanceNursery(1440);
            if (b.Trimester!=2) return;
            home.AdvanceNursery(Nursery.Term-1440-120);
            if (b.Trimester!=3) return;
            var data=home.Snapshot(actors[0].residentPosition,actors[1].residentPosition);
            var copy=JsonUtility.FromJson<HouseholdSnapshot>(JsonUtility.ToJson(data));
            trialPregnancy=copy!=null && copy.Valid() && Household.Restore(copy).Baby.Remaining==120;
            SyncNursery();
        }

        private bool CheckTrialSave()
        {
            // Outside frame capture. Never write to the real household folder.
            string folder=Path.Combine(Application.temporaryCachePath,"everlife-nursery-"+Guid.NewGuid().ToString("N"));
            try
            {
                var store=new LifeStore(folder);
                var state=home.Snapshot(actors[0].residentPosition,actors[1].residentPosition);
                if (!store.SaveFamily(state,out _) || !store.LoadFamily(out var loaded,out bool backup) || backup) return false;
                var restored=Household.Restore(loaded);
                var b=restored.Baby;
                int child=b.Child;
                if (child!=5 || restored.Tree.Count!=6 || !restored.Tree[child].HasParent(0) ||
                    !restored.Tree[child].HasParent(1) || !restored.Tree.Siblings(child,3) ||
                    !restored.Tree.Related(child,2) || b.Expecting || restored.Bond.Divorces!=1) return false;
                for (int k=0;k<5;k++) if (Math.Abs(b.Need(k)-home.Baby.Need(k))>.001) return false;
                return !restored.AdvanceNursery(1) && restored.Tree.Count==6;
            }
            catch(Exception e) when (e is IOException || e is UnauthorizedAccessException || e is ArgumentException)
            { return false; }
            finally
            {
                try { if (Directory.Exists(folder)) Directory.Delete(folder,true); }
                catch(IOException) {} catch(UnauthorizedAccessException) {}
            }
        }
    }
}
