extends RefCounted
## Framing uses local metres, shared unchanged between the two generations.
const IDS := ["face_side","face_angle","face_hair","actor_hand","taxi_front","taxi_side","taxi_rear",
	"taxi_wheel","taxi_light","taxi_driver","taxi_passenger","apartment_eye","living_detail"]
const LABELS := ["Лицо · профиль","Лицо · три четверти","Волосы","Кисть","Такси · спереди","Такси · сбоку",
	"Такси · сзади","Колесо","Фара","Место водителя","Место пассажира","Квартира · уровень глаз","Мебель · крупно"]
const CAMERAS := {
	"face_side": ["actor",Vector3(0.0,1.61,0.03),Vector3(0.61,0.02,0.03)],
	"face_angle":["actor",Vector3(0.0,1.61,0.03),Vector3(0.31,0.09,0.44)],
	"face_hair":["actor",Vector3(0.0,1.675,0.00),Vector3(0.34,0.20,0.36)],
	"actor_hand":["actor",Vector3(0.27,0.77,0.06),Vector3(0.39,0.10,0.35)],
	"taxi_front":["taxi",Vector3(0,0.76,0.25),Vector3(0.10,1.02,5.8)],
	"taxi_side":["taxi",Vector3(0,0.79,0),Vector3(5.5,1.02,0.32)],
	"taxi_rear":["taxi",Vector3(0,0.72,-0.2),Vector3(3.3,1.34,-4.33)],
	"taxi_wheel":["taxi",Vector3(0.93,0.34,1.45),Vector3(1.17,0.21,0.24)],
	"taxi_light":["taxi",Vector3(0.69,0.72,2.21),Vector3(0.56,0.12,1.16)],
	"taxi_driver":["taxi",Vector3(-0.08,0.89,1.12),Vector3(-0.34,0.25,-0.89)],
	"taxi_passenger":["taxi",Vector3(0.02,0.92,1.1),Vector3(0.42,0.26,-0.94)],
	"apartment_eye":["apartment",Vector3(-3.4,1.25,0.35),Vector3(2.0,0.36,3.08)],
	"living_detail":["apartment",Vector3(-4.08,0.76,1.45),Vector3(1.01,0.43,1.13)],
}
