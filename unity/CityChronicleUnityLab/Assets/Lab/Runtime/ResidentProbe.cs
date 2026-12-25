using System;

namespace City050.Lab {
// Synthetic CPU probe only. No additional actors, pathfinding, economy or saves.
internal sealed class ResidentProbe {
    struct Resident {
        public int home,work,destination;
        public double position;
    }
    readonly Resident[] people=new Resident[100];
    internal int Ticks {get;private set;}
    internal double Position(int index)=>people[index].position;
    internal ResidentProbe(){Reset();}
    internal void Reset(){
        Ticks=0;
        for(int i=0;i<people.Length;i++)
            people[i]=new Resident{home=i%20,work=30+i%7,position=i%20};
    }
    internal void Advance(double seconds){
        while(Ticks<(int)(seconds*10)){
            for(int i=0;i<people.Length;i++){
                ref var person=ref people[i];
                person.destination=((Ticks+i)%1200<600)?person.work:person.home;
                double distance=person.destination-person.position;
                person.position+=Math.Max(-.14,Math.Min(.14,distance));
            }
            Ticks++;
        }
    }
}
}
