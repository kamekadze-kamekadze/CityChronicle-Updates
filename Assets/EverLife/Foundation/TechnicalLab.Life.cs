using System;
using System.IO;
using UnityEngine;

namespace EverLife.Foundation
{
    public sealed partial class TechnicalLab
    {
        private Household home=new Household(), savedHome;
        private LifeSession life => home.Current;
        private static readonly string[] Names={FamilyTree.FirstName,FamilyTree.SecondName};
        private static readonly Vector2[] Meeting={new Vector2(1f,.75f),new Vector2(2f,.75f)};
        private int secondCompleted, secondImproved, memberSwitches;
        private double clockDrift;
        private LifeStore lifeStore;
        private bool lifeReady, saveBlocked, lifeDirty;
        private float nextLifeSave;
        private int actionMask, completedJobs, autoCompleted, autoImproved, routeFailures;
        private double lowestHealth;
        private int moodMask;
        private bool odorObserved, odorCleared;
        private static readonly string[] NeedNames = { "Сытость","Энергия","Гигиена","Туалет","Досуг","Общение" };
        private static readonly string[] Verb = { "Поесть","Поспать","Принять душ","В туалет","Отдохнуть","Позвонить","Флирт" };
        private static readonly string[] Item = { "Холодильник","Кровать","Душ","Унитаз","Диван","Диван" };
        private static readonly Vector2[] Approach = {
            new Vector2(-.75f,.5f), new Vector2(1.5f,3.25f), new Vector2(-.75f,3.25f),
            new Vector2(-.25f,3.5f), new Vector2(2.75f,-1.25f), new Vector2(2.75f,-1.25f) };
        private static readonly Vector2[] StepAside = {
            new Vector2(-.75f,1.25f),new Vector2(1.5f,2.5f),new Vector2(-.75f,2.5f),
            new Vector2(-.25f,2.75f),new Vector2(2.75f,-2f),new Vector2(2.75f,-2f) };
        private static readonly Bounds[] Fixture = {
            new Bounds(new Vector3(-1.62f,1.31f,.55f),new Vector3(.80f,1.8f,.86f)),
            new Bounds(new Vector3(3,.90f,3.66f),new Vector3(1.9f,1.15f,2.1f)),
            new Bounds(new Vector3(-1.47f,1.44f,4.1f),new Vector3(.82f,2.1f,1.14f)),
            new Bounds(new Vector3(-.4f,.78f,4.36f),new Vector3(.60f,.85f,.85f)),
            new Bounds(new Vector3(4.1f,.88f,-1.62f),new Vector3(2f,1.1f,1f)) };

        private void InitLife()
        {
            foreach (var dest in Approach)
                if (!navigation.TryRoute(Spawn,dest,routeScratch))
                    Debug.LogWarning("Unreachable action point " + dest);
            routeScratch.Clear();
            if (!Application.isEditor || !Application.isBatchMode)
                lifeStore=new LifeStore(Path.Combine(Application.persistentDataPath,"household"));
            nextLifeSave=Time.unscaledTime+45f;
            lifeReady=true;
            BuildLifeHud();
            ShowTools(false);
            if (lifeStore!=null && lifeStore.Exists) LoadLife();
            else SetStatus("Открой интерьер и коснись мебели или выбери потребность наверху.");
            RefreshLifeHud();
        }

        private void SaveLife(bool manual)
        {
            if (!lifeReady || lifeStore==null || measuringResident) return;
            if (saveBlocked) { if(manual) SetStatus("Запись отключена из-за повреждения слота."); return; }
            nextLifeSave=Time.unscaledTime+45f;
            if (!manual && !lifeDirty) return;
            if (!lifeStore.SaveFamily(home.Snapshot(actors[0].residentPosition,actors[1].residentPosition),out string error))
            { SetStatus("Не удалось сохранить. " + error); return; }
            lifeDirty=false;
            if (manual) SetStatus("Семья и игровое время сохранены.");
        }
        private void LoadLife()
        {
            if (!lifeReady || lifeStore==null || measuringResident) return;
            if (!lifeStore.LoadFamily(out HouseholdSnapshot data,out bool recovered))
            {
                saveBlocked=lifeStore.Exists;
                SetStatus(saveBlocked ? "Слот повреждён. Запись отключена для защиты данных." : "Ещё нет сохранения.");
                return;
            }
            saveBlocked=false;
            home=Household.Restore(data); ceremonyUntil=0; nextCareCheck=0;
            bool relocated=false;
            for (int i=0;i<actors.Length;i++)
            {
                var a=actors[i];
                a.Stop();
                var p=data.members[i].Position;
                if (!navigation.IsWalkable(p) || (i==1 && (actors[0].residentPosition-p).sqrMagnitude<.25f))
                {
                    p=i==0 || (actors[0].residentPosition-Spawn).sqrMagnitude>=.25f ? Spawn : Household.SecondSpawn;
                    relocated=true;
                }
                a.residentPosition=p;
                ClearPose(a);
            }
            SetResidentSelected(true);
            SetInterior(InHouse(active.residentPosition));
            lifeDirty=false;
            RefreshLifeHud();
            SetStatus(relocated ? "Загрузка у входа — старая клетка занята." :
                recovered ? "Восстановлена резервная копия." : "Игра загружена. Очередь очищена.");
        }
        private void ResetJobMotion()
        {
            home.Release(home.Selected); active.Stop(); ClearPose(active);
        }

        private bool PlayerWalk(Vector2 destination)
        {
            if (life.Count!=0 && !life.IsAutomatic)
            { SetStatus("Для свободной ходьбы отмени действия в очереди."); return false; }
            // Validate first. An unreachable tap must not interrupt a valid action.
            if (!navigation.TryRoute(active.residentPosition,destination,routeScratch))
            { SetStatus("Место недоступно. Выбери свободный участок."); return false; }
            if (home.Baby.Parent==home.Selected) StopCare();
            CancelConversation();
            ResetJobMotion();
            active.residentRoute.AddRange(routeScratch);
            life.ManualWalk();
            lifeDirty=true; RefreshLifeHud();
            return true;
        }

        private void CancelConversation()
        {
            if (!home.Talking) return;
            home.CancelTalk(); ceremonyUntil=0;
            foreach (var a in actors) { a.Stop(); ClearPose(a); }
        }

        private void Invite(bool cheer) => AskForMeeting(cheer ? SocialAction.Cheer : SocialAction.Chat);
        private void AskForMeeting(SocialAction topic)
        {
            if (measuringResident || home.Talking) return;
            if (!StartConversation(topic))
            { SetStatus("Для встречи оба должны закончить ручные действия и ходьбу."); return; }
            SetInterior(true);
            SetStatus(Topics[(int)topic]+" · "+Names[home.Speaker]+" и "+Names[1-home.Speaker]+
                (home.Rate==0 ? " · Сними паузу для встречи." : " · Нажми на действие для отмены."));
            RefreshLifeHud();
        }

        private bool StartConversation(SocialAction topic)
        {
            for (int i=0;i<actors.Length;i++)
            {
                var a=actors[i];
                if ((a.Moving && !a.jobWalking) || !navigation.TryRoute(a.residentPosition,Meeting[i],routeScratch))
                    return false;
            }
            if (!home.BeginMeeting(topic)) return false;
            ceremonyUntil=0;
            for (int i=0;i<actors.Length;i++)
            {
                var a=actors[i];
                a.Stop(); ClearPose(a);
                Route(a,Meeting[i]);
            }
            return true;
        }

        private void CancelOrder(int index)
        {
            if (measuringResident) return;
            if (index==0 && home.Baby.Parent==home.Selected)
            {
                StopCare(); SetStatus("Уход отменён."); return;
            }
            if (home.Talking && index==0)
            {
                CancelConversation(); SetStatus("Встреча отменена для обоих."); RefreshLifeHud(); return;
            }
            if (index<0 || index>=life.Count) return;
            if (index==0) ResetJobMotion();
            life.Cancel(index); lifeDirty=true;
            SetStatus(index==0 && life.Autonomy!=AutonomyLevel.Off
                ? "Отменено. Самостоятельные решения через 30 игровых минут." : "Действие отменено.");
            RefreshLifeHud();
        }
        private void Order(HomeAction action)
        {
            if (measuringResident) return;
            CancelConversation();
            if (home.Baby.Parent==home.Selected) StopCare();
            bool interrupt=life.IsAutomatic || (life.Count==0 && active.Moving);
            if (!life.Add(action)) { SetStatus("В очереди уже шесть действий."); return; }
            if (interrupt) ResetJobMotion();
            SetResidentSelected(true);
            if (!inside) SetInterior(true);
            SetStatus(life.Speed==0 ? "Команда добавлена. Сними паузу для выполнения." : "Для отмены нажми на действие в очереди.");
            RefreshLifeHud();
        }
        private bool TryFurniture(Ray ray)
        {
            if (!inside || toolsVisible) return false;
            float nearest=float.MaxValue; int choice=-1;
            for(int i=0;i<Fixture.Length;i++)
                if(Fixture[i].IntersectRay(ray,out float d) && d<nearest)
                { nearest=d; choice=i; }
            if ((CribBounds.IntersectRay(ray,out float cribDistance) && cribDistance<nearest) ||
                (MatBounds.IntersectRay(ray,out float matDistance) && matDistance<nearest))
            { OpenNursery(); return true; }
            if(choice<0) return false;
            OpenWheel(choice); return true;
        }
        private void ClearPose(Actor a)
        {
            if (a.hips==null) return;
            a.leftArm.localRotation=a.rightArm.localRotation=Quaternion.identity;
            a.leftLeg.localRotation=a.rightLeg.localRotation=Quaternion.identity;
            a.hips.localRotation=Quaternion.identity; a.hips.localPosition=Vector3.zero;
            PositionResident(a);
        }
        private void PoseFor(Actor a,int i)
        {
            Vector3 look=Fixture[Math.Min(i,4)].center-a.resident.position; look.y=0f;
            if (look.sqrMagnitude>.001f) a.resident.rotation=Quaternion.LookRotation(look);
            if (i==1)
            {
                // Visual pose only; the validated approach cell remains the navigation position.
                a.resident.position=new Vector3(3f,1.37f,2.74f);
                a.resident.rotation=Quaternion.identity;
                a.hips.localRotation=Quaternion.Euler(-90f,180f,0f);
                a.hips.localPosition=Vector3.zero;
            }
            else if (i==4 || i==5)
            {
                a.resident.position=new Vector3(4.1f,.15f,-1.5f);
                a.resident.rotation=Quaternion.identity;
                a.leftLeg.localRotation=a.rightLeg.localRotation=Quaternion.Euler(-80f,0,0);
                if(i==5) a.leftArm.localRotation=Quaternion.Euler(-140f,0,0);
            }
            else if(i==3)
            {
                a.resident.position=new Vector3(-.4f,.12f,4.22f);
                a.resident.rotation=Quaternion.Euler(0,180f,0);
                a.leftLeg.localRotation=a.rightLeg.localRotation=Quaternion.Euler(-80f,0,0);
            }
            else if (i==2)
            {
                a.resident.position=new Vector3(-1.47f,.67f,4.05f);
                a.resident.rotation=Quaternion.Euler(0,180f,0);
                a.leftArm.localRotation=a.rightArm.localRotation=Quaternion.Euler(-145f+Mathf.Sin(a.stride*2f)*15f,0,0);
            }
            else if (i==0)
                a.rightArm.localRotation=Quaternion.Euler(-95f+Mathf.Sin(a.stride*3f)*17f,0,0);
        }

        private bool trialConflict, trialEngaged, trialMarried, trialTreeValid, trialGuard;
        private static readonly SocialAction[] TrialMeetings={
            SocialAction.Cheer, SocialAction.Flirt, SocialAction.Argue, SocialAction.MakeUp,
            SocialAction.Propose, SocialAction.Wedding, SocialAction.Divorce };

        private void CheckTrialFamily()
        {
            // Validate persistence without touching either of the player's save files.
            var snapshot=home.Snapshot(actors[0].residentPosition,actors[1].residentPosition);
            var data=JsonUtility.FromJson<HouseholdSnapshot>(JsonUtility.ToJson(snapshot));
            if (data!=null && data.Valid())
            {
                var copy=Household.Restore(data);
                var t=copy.Tree;
                trialTreeValid=t[0].name==FamilyTree.FirstName && t[0].female &&
                    t[1].name==FamilyTree.SecondName && !t[1].female && t.Count==5 && t[0].HasParent(2) && t.Siblings(3,4) &&
                    t[3].HasParent(0) && t[3].HasParent(1) && t[4].HasParent(0) && t[4].HasParent(1) &&
                    t.Related(2,4) && !t.Related(0,1) && copy.Bond.Divorces==1 && !copy.Bond.Couple;
            }
            var siblings=new Household();
            trialGuard=siblings.AddRelative(0,RelativeKind.SharedParent)>=0 &&
                siblings.Tree.Siblings(0,1) && !siblings.BeginMeeting(SocialAction.Flirt) &&
                !siblings.BeginMeeting(SocialAction.Couple) && siblings.BeginMeeting(SocialAction.Chat);
        }
        private void AfterTrialMeeting()
        {
            trialConflict|=home.Bond.Conflict;
            if (home.Topic==SocialAction.Propose) trialEngaged=home.Bond.Engaged;
            if (home.Topic==SocialAction.Wedding)
            {
                trialMarried=home.Bond.Married;
                home.AddRelative(0,RelativeKind.Mother);
                home.AddRelative(0,RelativeKind.Son);
                home.AddRelative(1,RelativeKind.Daughter);
                StartTrialPregnancy();
            }
            if (home.Conversations>=TrialMeetings.Length) { CheckTrialFamily(); return; }
            if (!StartConversation(TrialMeetings[home.Conversations])) routeFailures++;
        }
        private void BeginLifeTrial()
        {
            trialBirthdays=0; trialSteps=trialBlocks=trialGrowthSaved=false;
            savedHome=home; trialConflict=false; trialPregnancy=false; trialBirths=0; trialEnergy=-1;
            trialEngaged=trialMarried=trialTreeValid=trialGuard=false;
            metadata.transform.parent.gameObject.SetActive(false);
            lifeTop.gameObject.SetActive(true);
            // Isolated household. Both will choose the fridge after meeting.
            home=Household.Restore(new HouseholdSnapshot { schema=5,
                relationship=new RelationshipSnapshot { couple=true, friendship=new[]{42,42}, romance=new[]{40,40} },
                members=new[] {
                new LifeSnapshot { schema=2, autonomy=(int)AutonomyLevel.Full, minutes=480,
                    needs=new double[] {5,48,9,23,18,6}, x=Spawn.x, z=Spawn.y },
                new LifeSnapshot { schema=2, autonomy=(int)AutonomyLevel.Full, minutes=480,
                    needs=new double[] {4,96,98,95,96,75}, x=Household.SecondSpawn.x, z=Household.SecondSpawn.y }
            } });
            SyncNursery();
            home.SetSpeed(5);
            moodMask=1<<(int)life.Mood; lowestHealth=life.Health;
            odorObserved=life.Odor; odorCleared=false;
            actionMask=completedJobs=autoCompleted=autoImproved=routeFailures=0;
            secondCompleted=secondImproved=memberSwitches=0; clockDrift=0;
            foreach (var a in actors) ClearPose(a);
            SelectMember(1);
            if (!StartConversation(TrialMeetings[0])) routeFailures++;
            SelectMember(0);
        }

        private void FinishLifeTrial()
        {
            metadata.transform.parent.gameObject.SetActive(toolsVisible);
            lifeTop.gameObject.SetActive(!toolsVisible);
            report.lifeActions=completedJobs; report.lifeMask=actionMask;
            report.autoCompleted=autoCompleted; report.autoImproved=autoImproved;
            report.routeFailures=routeFailures;
            report.moodMask=moodMask; report.lowestHealth=lowestHealth; report.finalHealth=home[0].Health;
            report.odorCleared=odorCleared;
            report.lifeMinutes=home[0].Minutes-480d;
            report.secondDistance=actors[1].distance; report.secondArrivals=actors[1].arrivals;
            report.secondCompleted=secondCompleted; report.secondImproved=secondImproved;
            report.reservationWaits=home.Waits; report.handoffs=home.Handoffs;
            report.conversations=home.Conversations; report.memberSwitches=memberSwitches;
            report.clockDrift=clockDrift;
            report.socialMask=home.Bond.CompletedMask;
            report.socialRefusals=home.Bond.Refusals;
            report.friendshipA=home.Bond.Friendship(0); report.friendshipB=home.Bond.Friendship(1);
            report.romanceA=home.Bond.Romance(0); report.romanceB=home.Bond.Romance(1);
            report.conflictResolved=trialConflict && !home.Bond.Conflict;
            report.engagementPassed=trialEngaged; report.marriagePassed=trialMarried;
            report.weddings=home.Bond.Weddings; report.divorces=home.Bond.Divorces;
            report.familyCount=home.Tree.Count;
            report.familyRestored=trialTreeValid; report.kinshipGuard=trialGuard;
            report.pregnancyPassed=trialPregnancy;
            report.births=trialBirths;
            report.sleepRecovered=trialEnergy>=0 && home.Baby.SleepLeft==0 && home.Baby.Need(4)>trialEnergy;
            report.careCount=home.Baby.Completed;
            report.careMask=home.Baby.ImprovedMask;
            report.birthdays=trialBirthdays;
            report.walking=home.Baby.Walking;
            report.building=home.Baby.Building;
            report.stepsObserved=trialSteps;
            report.blocksObserved=trialBlocks;
            report.nurseryRestored=home.Baby.Born && CheckTrialSave();
            report.toddlerRestored=report.nurseryRestored && trialGrowthSaved;
            home=savedHome; savedHome=null; ceremonyUntil=0; SyncNursery();
            ceremony.gameObject.SetActive(false);
        }

        private void TickPerson(int index,float seconds,int rate,bool plan)
        {
            Actor a=actors[index];
            LifeSession person=home[index];
            bool visible=!measuringResident && !toolsVisible && home.Selected==index;
            if (home.Baby.Parent!=index && !home.Talking && plan && !a.Moving && person.TryPlan() && visible)
            {
                int need=(int)person.Job(0);
                SetStatus($"{Names[index]} · {Verb[need]} · {NeedNames[need]} {person.Need(need):F0}%.");
                RefreshLifeHud();
            }
            if (person.Count>0 && !person.Using && !a.jobWalking && home.Reserve(index))
            {
                int k=LifeSession.NeedFor(person.Job(0));
                if (Route(a,Approach[k]))
                {
                    a.jobWalking=true;
                    var other=actors[1-index];
                    if (home.Baby.Parent!=1-index && !other.Moving && !home[1-index].Using && !home[1-index].Napping &&
                        (other.residentPosition-Approach[k]).sqrMagnitude<.25f)
                        Route(other,StepAside[k]);
                }
                else
                {
                    routeFailures++; home.Release(index); person.RouteFailed();
                    if (visible) SetStatus("Нет пути к предмету. Повтор через 30 игровых минут.");
                }
            }
            for (int s=0;s<rate;s++) TickResident(a,person,seconds);
            if (a.jobWalking && !a.Moving)
            {
                a.jobWalking=false;
                int k=LifeSession.NeedFor(person.Job(0));
                if ((a.residentPosition-Approach[k]).sqrMagnitude<.00001f)
                {
                    person.Arrive(); a.jobStartNeed=person.Need(k);
                    int job=(int)person.Job(0);
                    if (visible) SetStatus(Names[index]+" · "+Verb[job]+" · "+LifeSession.Durations[job]+" мин.");
                }
                else { routeFailures++; home.Release(index); person.RouteFailed(); }
            }
            int verb=person.Using ? (int)person.Job(0) : -1;
            int current=verb<0 ? -1 : LifeSession.NeedFor((HomeAction)verb);
            if (current>=0) PoseFor(a,current);
            bool automatic=person.IsAutomatic;
            var before=person.Mood;
            bool finished=person.Advance(seconds,a.Moving || home.Talking || home.Baby.Parent==index,rate,index==0 && home.Baby.Expecting);
            if (measuringResident && index==0)
            {
                moodMask|=1<<(int)person.Mood;
                lowestHealth=Math.Min(lowestHealth,person.Health);
                odorObserved|=person.Odor;
                if (odorObserved && !person.Odor) odorCleared=true;
            }
            if (finished)
            {
                home.Release(index);
                bool improved=person.Need(current)>a.jobStartNeed;
                if (measuringResident && index==0)
                {
                    completedJobs++;
                    if(automatic) autoCompleted++;
                    if(improved) actionMask|=1<<current;
                    if(improved && automatic) autoImproved|=1<<current;
                }
                else if (measuringResident && automatic)
                {
                    secondCompleted++;
                    if(improved) secondImproved|=1<<current;
                }
                else if (visible) SetStatus(Names[index]+" · Готово — "+Verb[verb]+".");
                ClearPose(a);
            }
            if (visible && before!=person.Mood && person.Mood!=Emotion.Calm) ExplainMood();
        }

        private void TickLife(float dt,bool locked)
        {
            if (!lifeReady || SocialOpen || (locked && !measuringResident)) return;
            int rate=home.Rate;
            if (rate>0)
            {
                float seconds=Mathf.Min(dt,.25f);
                bool plan=measuringResident || (!toolsVisible && !wheel.gameObject.activeSelf);
                if (plan && home.Baby.Born) PlanCare();
                for (int i=0;i<actors.Length;i++) TickPerson(i,seconds,rate,plan);
                TickNursery((double)seconds*rate);
                if (home.Talking && !actors[0].Moving && !actors[1].Moving)
                {
                    for (int i=0;i<actors.Length;i++)
                    {
                        Actor a=actors[i];
                        a.resident.rotation=Quaternion.LookRotation(i==0 ? Vector3.right : Vector3.left);
                        float gesture=home.Topic==SocialAction.Argue ? -98f : home.Topic==SocialAction.Flirt ? -30f : -60f;
                        if (home.Topic==SocialAction.Wedding)
                        {
                            float lift=Mathf.SmoothStep(12f,85f,(float)home.TalkMinutes/6f);
                            a.leftArm.localRotation=a.rightArm.localRotation=Quaternion.Euler(-lift,0,0);
                        }
                        else a.rightArm.localRotation=Quaternion.Euler(gesture+22f*Mathf.Sin(a.stride*2f+i*3f),0,0);
                    }
                    if (home.AdvanceTalk(seconds*rate,true))
                    {
                        foreach (var a in actors) ClearPose(a);
                        if (home.Topic==SocialAction.Wedding && home.Bond.Married) ceremonyUntil=Time.unscaledTime+4f;
                        if (measuringResident) AfterTrialMeeting();
                        else { ShowReply(); RefreshLifeHud(); }
                    }
                }
                if (measuringResident) clockDrift=Math.Max(clockDrift,Math.Abs(home[0].Minutes-home[1].Minutes));
                else lifeDirty=true;
            }
            UpdateCeremony();
            if (!measuringResident && lifeStore!=null && !saveBlocked && Time.unscaledTime>=nextLifeSave) SaveLife(false);
            if (Time.unscaledTime>=nextLifeHud) RefreshLifeHud();
        }
    }
}
