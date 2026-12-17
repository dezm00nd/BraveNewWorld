"""Create the stock databases and the standalone build's generated fallback."""

import argparse
import json
import sqlite3
from pathlib import Path


SCHEMA = """
CREATE TABLE parameters (
    key TEXT PRIMARY KEY,
    section TEXT NOT NULL,
    label TEXT NOT NULL,
    unit TEXT NOT NULL,
    kind TEXT NOT NULL CHECK (kind IN ('int', 'real', 'bool', 'text', 'json')),
    value TEXT NOT NULL,
    minimum REAL,
    maximum REAL
);
PRAGMA user_version = 1;
"""


files = {}


def group(database, prefix, section, fields):
    table = files.setdefault(database, [])
    for key, label, value, unit, low, high in fields:
        kind = {int: "int", float: "real", bool: "bool", str: "text"}.get(type(value), "json")
        table.append((prefix + "." + key, section, label, unit, kind, value, low, high))


group("balance", "player", "Герой и выносливость", [
    ("health", "Максимум здоровья", 100, "ед.", 1, 10000),
    ("radius", "Радиус столкновения", 12.0, "пикс.", 3, 30),
    ("walk_speed", "Скорость ходьбы", 200 / 3, "пикс./с", 10, 1000),
    ("stamina", "Максимум выносливости", 100.0, "ед.", 10, 10000),
    ("run_drain", "Расход при беге", 24.0, "ед./с", 0, 1000),
    ("run_resume", "Порог возобновления бега", 20.0, "ед.", 0, 10000),
    ("walk_recovery", "Восстановление при ходьбе", 9.0, "ед./с", 0, 1000),
    ("stand_recovery", "Восстановление стоя", 15.0, "ед./с", 0, 1000),
    ("sofa_recovery", "Восстановление на диване", 30.0, "ед./с", 0, 1000),
    ("bed_recovery", "Восстановление на кровати", 45.0, "ед./с", 0, 1000),
    ("walk_stride", "Расстояние между шагами", 91.0, "пикс.", 8, 500),
    ("run_stride", "Расстояние между шагами при беге", 106.0, "пикс.", 8, 500),
    ("walk_noise", "Слышимость ходьбы", 105.0, "пикс.", 0, 2000),
    ("run_noise", "Слышимость бега", 215.0, "пикс.", 0, 2000),
    ("interact_range", "Дальность взаимодействия", 55.0, "пикс.", 15, 200),
])
group("balance", "unarmed", "Рукопашный бой", [
    ("fall_chance", "Шанс сбить зомби с ног", 20, "%", 0, 100),
    ("prone_seconds", "Время на земле после падения", 3.0, "с", 0.1, 30),
    ("shove_distance", "Дистанция отталкивания", 34.0, "пикс.", 0, 180),
    ("reach", "Дальность толчка и удара ногой", 42.0, "пикс.", 12, 150),
    ("cooldown", "Интервал между действиями", 0.46, "с", 0.05, 5),
    ("stomp_damage", "Урон удара ногой по телу", 5, "ед.", 1, 200),
    ("stomp_head_damage", "Урон удара ногой по голове", 20, "ед.", 1, 200),
])
group("balance", "survival", "Голод и жажда", [
    ("hunger_rate", "Рост голода", 0.20, "п. п./с", 0, 100),
    ("thirst_rate", "Рост жажды", 0.07, "п. п./с", 0, 100),
    ("health_recovery_minutes", "Интервал восстановления здоровья", 10.0, "игр. мин.", 1, 1440),
    ("health_recovery_fed", "Восстановление здоровья при сытости", 2.0, "%", 0, 100),
    ("health_recovery_mild_hunger", "Восстановление здоровья при лёгком голоде", 1.0, "%", 0, 100),
    ("clothing_wear_per_hit", "Износ одежды за попадание", 5, "%", 0, 100),
    ("deprivation_damage", "Урон от критической потребности", 2.0, "ед./с", 0, 100),
    ("sink_water", "Утоление жажды из раковины", 36.0, "п. п.", 0, 100),
    ("sink_noise", "Слышимость раковины", 90.0, "пикс.", 0, 2000),
    ("carry_limit", "Максимальный вес рюкзака", 10000, "г", 1, 1000000),
])
group("balance", "sewing", "Ремонт одежды", [
    ("repair_points", "Среднее восстановление прочности за ремонт", 10, "п. п.", 1, 100),
    ("repair_bonus_per_level", "Прибавка к ремонту за уровень шитья", 1, "п. п.", 0, 100),
    ("xp_per_repair", "Опыт за ремонт на первом уровне", 0.5, "очк.", 0, 1000),
    ("xp_reduction_per_level", "Снижение опыта за каждый следующий уровень", 20.0, "%", 0, 100),
    ("repair_deviation", "Стандартное отклонение восстановления прочности", 5.0, "п. п.", 0, 100),
    ("repair_seconds", "Время ремонта на первом уровне шитья", 10.0, "с", 0.1, 600),
    ("repair_time_reduction_per_level", "Сокращение времени ремонта за уровень шитья", 10.0, "%", 0, 90),
    ("tear_seconds", "Время разбора одежды", 10.0, "с", 0.1, 600),
    ("needle_wear", "Износ иголки за один ремонт", 0.1, "п. п.", 0.1, 100),
    ("thread_use", "Расход ниток за один ремонт", 5.0, "% мотка", 0.1, 100),
    ("fabric_min", "Минимальный выход ткани", 1, "шт.", 1, 100),
    ("fabric_max", "Максимальный выход ткани", 3, "шт.", 1, 100),
])
group("balance", "night", "Сутки и сон", [
    ("day_seconds", "Длительность суток", 600.0, "с", 24, 86400),
    ("start_hour", "Время начала вылазки", 8.0, "ч", 0, 23.99),
    ("start_date", "Дата начала вылазки", {"year": 1992, "month": 6, "day": 1}, "год, месяц, день", None, None),
    ("morning_hour", "Начало утра", 6.0, "ч", 0, 11),
    ("night_hour", "Начало ночи", 20.0, "ч", 12, 23.99),
    ("twilight", "Длительность рассвета и сумерек", 1.0, "ч", 0.05, 4),
    ("spawn_multiplier", "Множитель спавна ночью", 2.0, "×", 0.1, 20),
    ("sleep_speed", "Ускорение времени во сне", 60.0, "×", 1, 240),
    ("sleep_step", "Шаг симуляции во сне", 0.08, "с", 0.01, 0.2),
    # NOAA nClimDiv Kentucky statewide daily minimum/maximum normals, 1961–1990.
    # Records 0150280007 (tminst) and 0150270007 (tmaxst), converted to Celsius.
    ("monthly_temperatures", "Температура по месяцам, январь — декабрь", [
        [-5.67, 4.78], [-3.94, 7.61], [1.33, 13.78], [6.06, 19.67],
        [10.89, 24.44], [15.61, 28.61], [18.0, 30.39], [17.22, 29.67],
        [13.5, 26.33], [6.56, 20.39], [1.89, 13.72], [-2.94, 7.44],
    ], "[мин., макс.] °C", None, None),
    ("temperature_peak", "Час максимальной температуры", 17.0, "ч", 0, 23.99),
    ("dark_near", "Затемнение рядом с героем", 0.34, "0–1", 0, 1),
    ("dark_far", "Затемнение вдали", 0.71, "0–1", 0, 1),
])
group("balance", "zombie", "Зомби и появление", [
    ("health", "Среднее здоровье зомби", 100, "ед.", 1, 1000),
    ("health_deviation", "Стандартное отклонение здоровья зомби", 25.0, "%", 0, 100),
    ("damage", "Базовый урон по герою", 12, "ед.", 0, 1000),
    ("damage_spread", "Разброс урона по герою в обе стороны", 50.0, "%", 0, 100),
    ("door_damage", "Урон зомби по двери", 1, "ед.", 1, 1000),
    ("radius", "Радиус столкновения", 10.0, "пикс.", 3, 30),
    ("vision", "Дальность зрения", 168.0, "пикс.", 0, 2000),
    ("attack_reach", "Дополнительная дальность укуса", 8.0, "пикс.", 0, 100),
    ("attack_cooldown", "Неуязвимость героя после укуса", 0.72, "с", 0.05, 30),
    ("player_knockback", "Отбрасывание героя", 28.0, "пикс.", 0, 300),
    ("speed_min", "Минимальная скорость", 32.0, "пикс./с", 1, 500),
    ("speed_max", "Максимальная скорость", 38.4, "пикс./с", 1, 500),
    ("stride", "Расстояние между шагами", 49.0, "пикс.", 8, 500),
    ("sight_memory", "Время преследования после потери цели", 3.5, "с", 0.1, 60),
    ("noise_memory", "Время преследования звука", 7.0, "с", 0.1, 60),
    ("door_interval", "Интервал ударов по двери", 0.95, "с", 0.05, 20),
    ("door_reach", "Дальность удара по двери", 31.0, "пикс.", 10, 80),
    ("repath_interval", "Интервал обновления маршрута", 0.24, "с", 0.05, 3),
    ("waypoint_radius", "Допуск прохождения точки маршрута", 6.0, "пикс.", 1, 14),
    ("spacing", "Дистанция между зомби", 25.0, "пикс.", 0, 150),
    ("spacing_force", "Сила расталкивания зомби", 3.0, "×", 0, 20),
    ("start_random", "Случайные зомби на старте", 52, "шт.", 0, 200),
    ("spawn_wave", "Зомби за один спавн", 4, "шт.", 1, 20),
    ("spawn_distance_m", "Мин. расстояние появления от героя", 20.0, "м", 0, 100),
    ("spawn_jitter", "Разброс интервала появления", 0.10, "0–1", 0, 0.9),
    ("spawn_attempts", "Попытки найти точку появления", 60, "шт.", 1, 500),
    ("spawn_spacing", "Расстояние между точками появления", 20.0, "пикс.", 0, 100),
    ("shelter_margin", "Запрет появления рядом с укрытием", 20.0, "пикс.", 0, 500),
    ("spawn_retry", "Повтор при занятой точке", 1.0, "с", 0.05, 60),
    ("solo_share", "Доля одиночек", 0.28, "0–1", 0, 1),
    ("group_limit", "Максимальный размер группы", 6, "шт.", 2, 20),
    ("group_join_distance", "Дальность поиска группы", 170.0, "пикс.", 10, 400),
    ("group_refresh", "Интервал поиска группы", 2.0, "с", 0.5, 15),
    ("wander_speed", "Доля скорости при блуждании", 0.35, "×", 0.05, 1),
    ("wander_distance", "Радиус выбора новой цели блуждания", 310.0, "пикс.", 30, 800),
    ("moan_min", "Минимальная пауза между стонами", 9.0, "с", 1, 120),
    ("moan_max", "Максимальная пауза между стонами", 18.0, "с", 1, 120),
    ("growl_min", "Минимальная пауза между рычанием", 2.4, "с", 0.5, 60),
    ("growl_max", "Максимальная пауза между рычанием", 4.5, "с", 0.5, 60),
])
for zone, label, chance, multiplier in [
    ("torso", "Тело", 35, 1.2), ("arms", "Руки", 25, 1.0), ("legs", "Ноги", 20, 1.5),
    ("neck", "Шея", 10, 3.0), ("head", "Голова", 10, 2.0),
]:
    group("balance", "zombie_hit", "Попадания зомби", [
        (f"{zone}_chance", f"{label} · шанс попадания", chance, "%", 0, 100),
        (f"{zone}_multiplier", f"{label} · множитель урона", multiplier, "×", 0, 10),
    ])

group("balance", "doors", "Двери и окна", [
    ("open_chance", "Шанс открыть закрытую дверь или окно", 0.20, "0–1", 0, 1),
    ("strength", "Прочность деревянной двери", 100, "ед.", 1, 1000),
    ("window_strength", "Прочность окна", 50, "ед.", 1, 1000),
    ("window_noise", "Слышимость разбитого окна", 265.0, "пикс.", 0, 2000),
    ("open_noise", "Слышимость открытия двери", 115.0, "пикс.", 0, 2000),
    ("close_noise", "Слышимость закрытия двери", 145.0, "пикс.", 0, 2000),
    ("climb_clearance", "Запас места при перелезании", 6.0, "пикс.", 0, 30),
    ("flash_seconds", "Длительность подсветки попадания", 0.17, "с", 0.01, 5),
])
group("balance", "session", "Сессия и настройки по умолчанию", [
    ("autosave", "Интервал автосохранения", 30.0, "с", 1, 600),
    ("fullscreen", "Полноэкранный режим", True, "", None, None),
    ("resolution", "Разрешение по умолчанию", "auto", "auto / 2560x1440 / 1920x1080 / 1280x720", None, None),
    ("details", "Высокая детализация", True, "", None, None),
    ("volume", "Общая громкость", 75, "%", 0, 100),
    ("player_steps", "Громкость шагов героя", 82, "%", 0, 100),
    ("zombie_steps", "Громкость шагов зомби", 82, "%", 0, 100),
    ("hits", "Громкость ударов", 84, "%", 0, 100),
    ("music", "Громкость музыки", 42, "%", 0, 100),
    ("spawn_seconds", "Интервал появления зомби", 20, "с", 1, 600),
    ("spawn_min", "Нижний предел ползунка спавна", 5, "с", 1, 600),
    ("spawn_max", "Верхний предел ползунка спавна", 60, "с", 1, 600),
])
group("balance", "skill", "Уровни навыков", [
    *[(f"level_{level}", f"Опыт для уровня {level}", goal, "очк.", 1, 1000000)
      for level, goal in enumerate([75, 150, 300, 500, 750, 1200, 2000, 4000, 10000], 2)],
])
group("items", "weapon", "Оружие", [
    ("name", "Название оружия", "Монтировка", "", None, None),
    ("grams", "Вес", 900, "г", 1, 100000),
    ("loot_chance", "Шанс добычи", 8.0, "%", 0, 100),
    ("points_per_hit", "Опыт за попадание", 1, "очк.", 0, 1000),
    ("damage", "Средний урон по зомби", 20, "ед.", 1, 1000),
    ("damage_deviation", "Стандартное отклонение урона по зомби", 25.0, "%", 0, 100),
    ("door_damage", "Урон по дверям и окнам", 20, "ед.", 1, 1000),
    ("range", "Радиус атаки", 35.0, "пикс.", 2.5, 300),
    ("cooldown", "Пауза между ударами", 0.34, "с", 0.02, 30),
    ("stamina_cost", "Выносливость за замах", 16.0, "ед.", 0, 1000),
    ("durability", "Запас прочности", 10000, "ед.", 1, 1000000),
    ("low_durability", "Порог предупреждения о поломке", 20.0, "%", 0, 100),
    ("base_wear", "Износ за попадание", 50, "ед.", 0, 10000),
    ("wear_step", "Снижение износа за уровень", 5, "ед.", 0, 10000),
    ("hit_noise", "Слышимость удара по зомби", 150.0, "пикс.", 0, 2000),
    ("door_noise", "Слышимость удара по двери", 225.0, "пикс.", 0, 2000),
    ("knockback", "Отбрасывание зомби", 22.0, "пикс.", 0, 300),
    ("swing_cone", "Ширина дуги удара (косинус)", 0.45, "−1–1", -1, 1),
    ("hit_flash", "Длительность подсветки зомби", 0.19, "с", 0.01, 5),
    ("stagger", "Задержка зомби после попадания", 0.08, "с", 0, 5),
    ("impact_flash", "Длительность эффекта попадания", 0.20, "с", 0.01, 5),
])
group("items", "loot", "Добыча", [
    ("drawer_watch_chance", "Шанс часов в ящике", 0.26, "0–1", 0, 1),
    ("zombie_watch_chance", "Шанс часов у зомби", 0.30, "0–1", 0, 1),
    ("digital_chance", "Доля электронных часов", 0.32, "0–1", 0, 1),
])

for product, name, grams, food, water, drink, low, high in [
    ("soda", "Газировка", 350, 3, 39, True, 2, 5),
    ("sandwich", "Бутерброд", 250, 32, 4, False, 2, 4),
    ("sausages", "Сосиски", 300, 25, 2, False, 2, 4),
    ("cheese", "Сыр", 200, 18, 1, False, 2, 5),
    ("milk", "Молоко", 500, 14, 26, True, 2, 4),
]:
    group("items", f"item.{product}", "Продукты", [
        ("name", "Название", name, "", None, None),
        ("grams", "Вес одной единицы", grams, "г", 1, 100000),
        ("loot_chance", "Шанс добычи", 100.0, "%", 0, 100),
        ("food", "Снижение голода", food, "п. п.", 0, 100),
        ("water", "Снижение жажды", water, "п. п.", 0, 100),
        ("drink", "Напиток", drink, "", None, None),
        ("loot_min", "Минимальное количество в стопке", low, "шт.", 1, 1000),
        ("loot_max", "Максимальное количество в стопке", high, "шт.", 1, 1000),
    ])
for key, name, grams in [("analog_watch", "Обычные часы", 60), ("digital_watch", "Электронные часы", 40)]:
    group("items", f"item.{key}", "Аксессуары", [
        ("name", "Название", name, "", None, None),
        ("grams", "Вес", grams, "г", 1, 100000),
        ("loot_chance", "Шанс добычи", 100.0, "%", 0, 100),
    ])

for key, name, grams in [("shirt", "Рубашка", 250), ("jeans", "Джинсы", 650)]:
    group("items", f"item.{key}", "Одежда", [
        ("name", "Название", name, "", None, None),
        ("grams", "Вес", grams, "г", 1, 100000),
    ])
for key, name, grams, chance, bonus in [("sneakers", "Кроссовки", 600, 40.0, 10), ("dress_shoes", "Туфли", 750, 30.0, 15)]:
    group("items", f"item.{key}", "Одежда", [
        ("name", "Название", name, "", None, None),
        ("grams", "Вес", grams, "г", 1, 100000),
        ("loot_chance", "Шанс добычи с зомби", chance, "%", 0, 100),
        ("stomp_bonus", "Бонус урона по лежащему зомби", bonus, "%", 0, 100),
    ])

for key, name, grams in [("needle", "Иголка", 5), ("thread", "Нитки", 15), ("rags", "Тряпки", 60), ("denim", "Джинсовая ткань", 180)]:
    fields = [
        ("name", "Название", name, "", None, None),
        ("grams", "Вес одной единицы", grams, "г", 1, 100000),
    ]
    if key in ("needle", "thread"):
        fields.append(("loot_chance", "Шанс добычи", 100.0, "%", 0, 100))
    group("items", f"item.{key}", "Швейные принадлежности", fields)

group("world", "map", "Карта и генерация", [
    ("play_area", "Границы района", [48, 124, 3728, 2704], "[x, y, ш., в.]", None, None),
    ("house", "Границы дома", [370, 204, 422, 365], "[x, y, ш., в.]", None, None),
    ("columns", "Колонок домов", 5, "шт.", 1, 20),
    ("rows", "Рядов домов", 4, "шт.", 1, 20),
    ("lot_spacing", "Шаг между домами", [710, 674], "[x, y]", None, None),
    ("shelter", "Зона укрытия", [93, 571, 120, 96], "[x, y, ш., в.]", None, None),
    ("pixels_per_meter", "Масштаб расстояний", 32.0, "пикс./м", 1, 100),
    ("grid_step", "Шаг навигационной сетки", 16, "пикс.", 8, 32),
    ("bucket_size", "Размер области поиска столкновений", 128, "пикс.", 32, 512),
])
group("world", "house", "Планировка домов", [
    ("walls", "Стены", [
        [370, 204, 103, 14], [529, 204, 263, 14], [778, 218, 14, 92], [778, 367, 14, 188],
        [370, 218, 14, 136], [370, 410, 14, 145], [370, 555, 75, 14], [501, 555, 161, 14],
        [722, 555, 70, 14], [591, 218, 14, 147], [591, 425, 14, 130],
    ], "[x, y, ш., в.]", None, None),
    ("doors", "Дверные проёмы", [[370, 354, 14, 56], [591, 365, 14, 60], [662, 555, 60, 14]], "[x, y, ш., в.]", None, None),
    ("windows", "Оконные проёмы", [[473, 204, 56, 14], [778, 310, 14, 57], [445, 555, 56, 14]], "[x, y, ш., в.]", None, None),
    ("furniture", "Мебель", [[539, 475, 33, 63], [605, 456, 45, 45], [741, 375, 37, 89]], "[x, y, ш., в.]", None, None),
    ("sofa", "Диван", [417, 268, 104, 38], "[x, y, ш., в.]", None, None),
    ("bed", "Кровать", [396, 450, 56, 79], "[x, y, ш., в.]", None, None),
    ("sink", "Раковина", [683, 218, 65, 30], "[x, y, ш., в.]", None, None),
    ("storage", "Ящики и холодильник", [[605, 218, 39, 30], [748, 218, 30, 30], [644, 218, 39, 30]], "[x, y, ш., в.]", None, None),
    ("yard", "Препятствия во дворах", [[270, 240, 54, 76], [520, 611, 112, 39]], "[x, y, ш., в.]", None, None),
])
group("audio", "audio", "Звуки и музыка", [
    ("sample_rate", "Частота будильника и интерфейса", 22050, "Гц", 8000, 48000),
    ("ui_sounds", "Параметры синтезируемых звуков", {"click": [530.0, 260.0, 0.09, 0.08, 0.16], "alarm": [920.0, 870.0, 0.63, 0.15, 0.03]}, "", None, None),
    ("effects", "Файлы звуковых эффектов", {
        "player_step": ["step_1.ogg", "step_2.ogg", "step_3.ogg"],
        "zombie_step": ["step_4.ogg", "step_5.ogg", "step_6.ogg"],
        "zombie_moan": ["zombie_moan_1.wav", "zombie_moan_2.wav", "zombie_moan_3.wav"],
        "zombie_growl": ["zombie_growl_1.wav", "zombie_growl_2.wav", "zombie_growl_3.wav"],
        "glass_break": ["glass_break.wav"],
        "swing": ["swing_1.wav", "swing_2.wav"],
        "impact": ["punch_1.ogg", "punch_3.ogg", "punch_5.ogg"],
        "door_open": ["door_open_01.ogg"], "door_close": ["wood_close_01.ogg"], "latch": ["lock_open_01.ogg"],
        "wood_hit": ["wood_hit_02.ogg", "wood_hit_04.ogg", "wood_hit_07.ogg"],
        "door_break": ["wood_breaking_01.ogg", "wood_breaking_02.ogg"],
        "water": ["water.mp3"], "consume": ["drink.wav"],
    }, "", None, None),
    ("playlist", "Плейлист", ["searching.ogg", "dark_intro.ogg", "surreal.mp3"], "", None, None),
    ("crossfade", "Плавный переход музыки", 2.4, "с", 0.1, 15),
    ("music_gain", "Базовый уровень музыки", -11.0, "дБ", -60, 0),
    ("distance", "Дальность слышимости", 430.0, "пикс.", 10, 3000),
    ("attenuation", "Сила затухания звука", 1.35, "×", 0.1, 6),
    ("spatial_voices", "Одновременные позиционные звуки", 16, "шт.", 4, 64),
    ("zombie_voices", "Одновременные голоса зомби", 4, "шт.", 1, 12),
    ("zombie_moan_gain", "Уровень стонов зомби", -14.0, "дБ", -60, 0),
    ("zombie_growl_gain", "Уровень рычания зомби", -10.0, "дБ", -60, 0),
    ("player_voices", "Одновременные звуки шагов героя", 3, "шт.", 1, 12),
])


def seed(root: Path, replace: bool) -> None:
    root.mkdir(parents=True, exist_ok=True)
    paths = {name: root / f"{name}.sqlite" for name in files}
    fallback = root / "defaults.json"
    if not replace and any(path.exists() for path in [*paths.values(), fallback]):
        raise SystemExit("Data already exists. Pass --replace to restore stock balance.")
    packed = {}
    for database, rows in files.items():
        path = paths[database]
        with sqlite3.connect(path) as connection:
            connection.executescript("DROP TABLE IF EXISTS parameters;\n" + SCHEMA)
            connection.executemany(
                "INSERT INTO parameters VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
                [(*row[:5], json.dumps(row[5], ensure_ascii=False), *row[6:]) for row in rows],
            )
            if database == "world":
                connection.executescript("""
                    DROP TABLE IF EXISTS legacy_house_parameters;
                    CREATE TABLE legacy_house_parameters AS SELECT * FROM parameters WHERE key GLOB 'house.*';
                    DELETE FROM parameters WHERE key GLOB 'house.*';
                """)
        packed[database] = {row[0]: row[5] for row in rows}
    fallback.write_text(json.dumps(packed, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--replace", action="store_true")
    args = parser.parse_args()
    seed(args.directory, args.replace)
