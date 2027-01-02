using UnityEngine;
using UnityEngine.UI;
using UnityEngine.Events;

namespace EverLife.Foundation
{
    public sealed partial class TechnicalLab
    {
        private RectTransform lifeTop, lifeBottom, wheel;
        private Text clock, feedback, lifeViewLabel, fixtureName, firstVerb, secondVerb;
        private readonly Text[] gauges=new Text[6], slots=new Text[6];
        private readonly Image[] levels=new Image[6], rates=new Image[5];
        private static readonly int[] Rates={0,1,2,3,5};
        private static readonly Color Ink=new Color(.13f,.26f,.30f), Jade=new Color(.04f,.47f,.40f);
        private bool toolsVisible;
        private int chosen;
        private float nextLifeHud;
        private readonly Image[] portraits=new Image[2];
        private Text autonomyLabel, moodLabel;
        private Button moodButton, flirtButton;
        private static readonly string[] Moods={"Спокоен","Счастлив","Грустит","Злится","Напряжён","Смущён","Влюблён","Устал"};
        private static readonly string[] FemaleMoods={"Спокойна","Счастлива","Грустит","Злится","Напряжена","Смущена","Влюблена","Устала"};
        private string CurrentMood => (home.Tree[home.Selected].female ? FemaleMoods : Moods)[(int)life.Mood];
        private static readonly string[] NeedAdvice={
            "Голод. Ниже 10% сытости здоровье снижается. Пора поесть.",
            "Мало сил. Поможет сон или отдых на диване.",
            "Пора в душ. При неприятном запахе общение помогает меньше.",
            "Срочно в туалет. При нуле снизится гигиена.",
            "Скучно. Отдых на диване поможет снять раздражение.",
            "Одиноко. Начни разговор или позвони с дивана." };

        private void ExplainMood()
        {
            if (measuringResident || toolsVisible) return;
            string detail=life.Napping ? "Дремота от усталости. Любая ручная команда прервёт сон." :
                life.Embarrassed ? "Неловкая ситуация. Гигиена снизилась, смущение скоро пройдёт." :
                life.FocusNeed>=0 ? NeedAdvice[life.FocusNeed] :
                life.SocialMoodActive ? "Настроение · "+CurrentMood+". Открой «Отношения», чтобы увидеть обе шкалы." :
                life.Mood==Emotion.InLove ? "После флирта общаться приятнее. Эффект длится два игровых часа." :
                life.Mood==Emotion.Happy ? "Хорошее настроение. Скорость ходьбы и польза от общения выше." :
                life.Health<100 ? "После еды сон или отдых помогут восстановить здоровье." :
                "Всё спокойно. Нажми на потребность, чтобы выбрать действие.";
            SetStatus(detail);
        }
        private static readonly string[] AutonomyNames={"Выкл.","Минимальная","Средняя","Полная"};
        private static readonly string[] AutonomyTips={
            "Только твои команды.", "Реагирует на срочные потребности до 15%.",
            "Сам заботится о потребностях до 35%.", "Действует, когда показатель падает до 55%."};

        private void CycleAutonomy()
        {
            if (measuringResident || toolsVisible) return;
            int mode=((int)life.Autonomy+1)%4;
            if (life.IsAutomatic) ResetJobMotion();
            life.SetAutonomy((AutonomyLevel)mode);
            lifeDirty=true;
            SetStatus(AutonomyTips[mode]);
            RefreshLifeHud();
        }

        private Button LifeButton(Transform parent,string title,float x,float y,float w,float h,
            UnityAction click,out Text caption)
        {
            var box=Rect(title,parent,new Vector2(x,y),new Vector2(x+w,y+h));
            var face=box.gameObject.AddComponent<Image>(); face.color=Ink;
            var button=box.gameObject.AddComponent<Button>();
            button.targetGraphic=face;
            button.onClick.AddListener(click);
            caption=Label(box,new Vector2(.025f,.03f),new Vector2(.975f,.97f),21,TextAnchor.MiddleCenter);
            caption.text=title; caption.color=Color.white;
            return button;
        }

        private void BuildLifeHud()
        {
            lifeTop=Panel(safeRoot,new Vector2(.015f,.875f),new Vector2(.985f,.985f));
            lifeBottom=Panel(safeRoot,new Vector2(.015f,.015f),new Vector2(.985f,.225f));
            moodButton=LifeButton(lifeTop,"Настроение",.005f,.08f,.166f,.84f,ExplainMood,out moodLabel);
            for(int i=0;i<6;i++)
            {
                int k=i;
                float x=.221f+i*.129f;
                var tile=LifeButton(lifeTop,NeedNames[i],.177f+.137f*i,.10f,.131f,.80f,()=>OpenWheel(k),out gauges[i]);
                tile.image.color=new Color(.86f,.91f,.92f);
                gauges[i].color=Ink;
                gauges[i].rectTransform.anchorMin=new Vector2(.02f,.16f);
                var track=Rect("Шкала",tile.transform,Vector2.zero,new Vector2(1f,.14f));
                levels[i]=track.gameObject.AddComponent<Image>(); levels[i].raycastTarget=false;
                LifeButton(lifeBottom,"Очередь "+(i+1),x,.405f,.123f,.323f,()=>CancelOrder(k),out slots[i]);
            }
            for (int i=0;i<2;i++)
            {
                int index=i;
                portraits[i]=LifeButton(lifeBottom,Names[i],.005f+i*.108f,.405f,.102f,.323f,
                    ()=>SwitchResident(index),out _).image;
            }
            LifeButton(lifeBottom,"Отношения",.005f,.749f,.102f,.241f,OpenSocial,out _).image.color=Rose;
            LifeButton(lifeBottom,"Подбодрить",.113f,.749f,.102f,.241f,()=>Invite(true),out _);
            nurseryButton=LifeButton(lifeBottom,"Детская",.221f,.749f,.15f,.241f,OpenNursery,out nurseryCaption);
            feedback=Label(lifeBottom,new Vector2(.378f,.736f),new Vector2(.764f,1f),19,TextAnchor.MiddleLeft);
            LifeButton(lifeBottom,"Автономия",.772f,.749f,.222f,.241f,CycleAutonomy,out autonomyLabel);
            clock=Label(lifeBottom,new Vector2(.008f,.025f),new Vector2(.155f,.36f),23,TextAnchor.MiddleCenter);
            for(int i=0;i<Rates.Length;i++)
            {
                int speed=Rates[i];
                rates[i]=LifeButton(lifeBottom,speed==0?"Пауза":"×"+speed,
                    .16f+i*.061f,.04f,.057f,.325f,()=>SetLifeSpeed(speed),out _).image;
            }
            LifeButton(lifeBottom,"Вид дома",.47f,.04f,.105f,.325f,ToggleInterior,out lifeViewLabel);
            lifeViewLabel.text=inside?"Снаружи":"Интерьер";
            LifeButton(lifeBottom,"Камера",.58f,.04f,.088f,.325f,ResetLot,out _);
            LifeButton(lifeBottom,"Сохранить",.673f,.04f,.105f,.325f,()=>SaveLife(true),out _);
            LifeButton(lifeBottom,"Загрузить",.783f,.04f,.10f,.325f,LoadLife,out _);
            LifeButton(lifeBottom,"Тесты",.888f,.04f,.106f,.325f,()=>ShowTools(true),out _);
            metadata.rectTransform.anchorMax=new Vector2(.84f,.98f);
            state.rectTransform.anchorMax=new Vector2(.84f,.40f);
            lockedDuringRun.Add(LifeButton(metadata.transform.parent,"К игре",.86f,.12f,.131f,.76f,
                ()=>ShowTools(false),out _));

            wheel=Rect("Действия",safeRoot,Vector2.zero,Vector2.one);
            var shade=wheel.gameObject.AddComponent<Image>(); shade.color=new Color(.02f,.09f,.12f,.39f);
            var dismiss=wheel.gameObject.AddComponent<Button>(); dismiss.targetGraphic=shade;
            dismiss.transition=Selectable.Transition.None; dismiss.onClick.AddListener(CloseWheel);
            var hub=Panel(wheel,new Vector2(.39f,.46f),new Vector2(.61f,.61f));
            fixtureName=Label(hub,Vector2.zero,Vector2.one,22,TextAnchor.MiddleCenter);
            LifeButton(wheel,"Выбрать действие",.395f,.647f,.21f,.11f,
                ()=>QueueFixture(chosen),out firstVerb).image.color=Jade;
            LifeButton(wheel,"Ещё действие",.63f,.48f,.19f,.11f,
                ()=>QueueFixture(chosen==4?5:4),out secondVerb).image.color=Jade;
            LifeButton(wheel,"Подойти",.18f,.48f,.19f,.11f,WalkToFixture,out _);
            flirtButton=LifeButton(wheel,"Флирт по телефону · 15 мин",.37f,.18f,.26f,.105f,
                ()=>QueueFixture((int)HomeAction.Flirt),out _);
            flirtButton.image.color=new Color(.61f,.22f,.39f);
            LifeButton(wheel,"Закрыть",.41f,.319f,.18f,.105f,CloseWheel,out _);
            wheel.gameObject.SetActive(false);
            BuildSocialPanel();
        }

        private void SetLifeSpeed(int speed)
        {
            home.SetSpeed(speed); RefreshLifeHud();
            SetStatus(speed==0?"Пауза. Можно планировать действия.":home.Rate!=speed?
                "Когда оба спят, время идёт в пять раз быстрее.":"Скорость ×"+speed);
        }

        private void ShowTools(bool visible)
        {
            if (SocialOpen) CloseSocial();
            toolsVisible=visible;
            metadata.transform.parent.gameObject.SetActive(visible);
            status.transform.parent.gameObject.SetActive(visible);
            lifeTop.gameObject.SetActive(!visible); lifeBottom.gameObject.SetActive(!visible);
            CloseWheel();
            if (visible) SetStatus("Тест временно заменит игру. По завершении оба жителя вернутся.");
            else RefreshLifeHud();
        }

        private void OpenWheel(int index)
        {
            if (toolsVisible || measuringResident) return;
            chosen=index;
            flirtButton.gameObject.SetActive(index>=4);
            int other=index==4?5:4;
            fixtureName.text=Item[index]+"\n"+NeedNames[index]+" · "+Mathf.RoundToInt((float)life.Need(index))+"%";
            firstVerb.text=Verb[index]+" · "+LifeSession.Durations[index]+" мин";
            secondVerb.transform.parent.gameObject.SetActive(index>=4);
            secondVerb.text=Verb[other]+" · "+LifeSession.Durations[other]+" мин";
            wheel.gameObject.SetActive(true); BlockGesture();
        }
        private void CloseWheel() { wheel.gameObject.SetActive(false); BlockGesture(); }
        private void QueueFixture(int index) { CloseWheel(); Order((HomeAction)index); }
        private void WalkToFixture()
        {
            CloseWheel();
            if (!PlayerWalk(Approach[chosen])) return;
            if (!inside) SetInterior(true);
            SetResidentSelected(true);
            SetStatus("Место назначения — "+Item[chosen]+".");
        }

        private void RefreshLifeHud()
        {
            nextLifeHud=Time.unscaledTime+.2f;
            if ((toolsVisible && !measuringResident) || clock==null) return;
            SyncNursery();
            for(int i=0;i<portraits.Length;i++) portraits[i].color=home.Selected==i ? Jade : Ink;
            autonomyLabel.text=life.MinutesOnHold>0
                ? $"Авто через {life.MinutesOnHold} мин · {AutonomyNames[(int)life.Autonomy]}"
                : "Автономия · "+AutonomyNames[(int)life.Autonomy];
            moodLabel.text=(life.Napping ? "Дремлет" : CurrentMood)+"\nЗдоровье "+Mathf.RoundToInt((float)life.Health)+"%";
            moodButton.image.color=life.Mood==Emotion.InLove ? new Color(.61f,.22f,.39f) :
                life.Mood==Emotion.Happy ? Jade : life.Mood==Emotion.Calm ? Ink : new Color(.63f,.31f,.10f);
            int m=(int)life.Minutes;
            clock.text=$"День {m/1440+1}   {m/60%24:00}:{m%60:00}";
            if (measuringResident && report!=null && life.Count>0)
                status.text=$"Тест {report.mode} · {capture.Seconds:F0} / {duration} с    {Verb[(int)life.Job(0)]}    Выполнено {completedJobs}    {clock.text}";
            for(int i=0;i<rates.Length;i++) rates[i].color=home.Rate==Rates[i]?Jade:Ink;
            for(int i=0;i<6;i++)
            {
                float v=(float)life.Need(i);
                gauges[i].text=(i==2 && life.Odor ? "Запах" : NeedNames[i])+"  "+Mathf.RoundToInt(v)+"%";
                levels[i].rectTransform.anchorMax=new Vector2(v*.01f,.14f);
                levels[i].color=v<20f?new Color(.83f,.21f,.12f):v<40f?new Color(.94f,.57f,.11f):Jade;
                var slot=slots[i].transform.parent.gameObject;
                var baby=home.Baby;
                if (i==0 && baby.Parent==home.Selected)
                {
                    slot.SetActive(true);
                    slot.GetComponent<Image>().color=Jade;
                    slots[i].text=CareLabels[(int)baby.Task]+" "+(active.Moving ? "→" :
                        (int)(baby.Worked*100/baby.TaskMinutes)+"%")+" ×";
                    continue;
                }
                if (i==0 && home.Talking)
                {
                    slot.SetActive(true);
                    slot.GetComponent<Image>().color=Jade;
                    slots[i].text=Topics[(int)home.Topic]+" "+
                        (home.TalkMinutes==0 ? "→" : (int)(home.TalkMinutes*100/Household.TalkDuration)+"%")+" ×";
                    continue;
                }
                slot.SetActive(i<life.Count);
                if (i>=life.Count) continue;
                int job=(int)life.Job(i);
                slot.GetComponent<Image>().color=i==0?Jade:Ink;
                string prefix=i==0?(life.Using?((int)(life.Elapsed*100/LifeSession.Durations[job]))+"% ":life.Speed==0?"II ":"→ "):(i+1)+". ";
                if (i==0 && home.Waiting(home.Selected)) prefix="Жду · ";
                if (life.IsAutomatic) slot.GetComponent<Image>().color=new Color(.18f,.33f,.57f);
                slots[i].text=(life.IsAutomatic?"Авто ":"")+prefix+Verb[job]+"  ×";
            }
        }
    }
}
