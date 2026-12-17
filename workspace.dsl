workspace "ІС динамічного планування та моніторингу гірських походів" "Модель C4 (ЛР № 8, ПІС). Автор: Мальковець Артем, ОІ-34" {

    !identifiers flat
    !impliedRelationships false

    properties {
        # За методичкою (розділ 2.10) технології не вказують на рівні системного контексту
        # і для зв'язків осіб; тому це правило перевірки знижено до рівня "info".
        "structurizr.inspection.model.relationship.technology" "info"
    }

    model {

        # ---------- Особи (актори ЛР № 6) ----------
        tourist = person "Турист" "Планує походи, навігує маршрутом офлайн, керує згодою на передачу геолокації, надсилає сигнал SOS"
        guide = person "Гід-контриб'ютор" "Повідомляє про перешкоди на стежках, створюючи маркери з фото"
        moderator = person "Модератор геоданих" "Розглядає інциденти перешкод, схвалює або відхиляє їх"
        parkRep = person "Представник нацпарку" "Оформлює B2B-підписку й переглядає теплові карти завантаженості своєї території"
        admin = person "Адміністратор системи" "Переглядає журнал аудиту передач точної геолокації"

        # ---------- Зовнішні системи (другорядні актори ЛР № 6, DEP ЛР № 1) ----------
        dsns = softwareSystem "ІС ДСНС" "Приймає SOS-повідомлення з координатами туриста й повертає номер звернення" "External"
        weather = softwareSystem "Погодний API (OpenWeather)" "Постачає швидкість вітру, опади й температуру для коригування прогнозу" "External"
        osm = softwareSystem "OpenStreetMap" "Постачає картографічні й рельєфні дані маршрутів" "External"
        payment = softwareSystem "Платіжний шлюз (Stripe)" "Проводить оплату підписок і повідомляє результат" "External"
        push = softwareSystem "Служба push-сповіщень (Firebase Cloud Messaging)" "Доставляє push-сповіщення на смартфони користувачів" "External"

        # ---------- Розроблювана система ----------
        hike = softwareSystem "ІС планування та моніторингу гірських походів" "Офлайн-навігація й планування походів із прогнозом часу, маркери перешкод, передача SOS до ДСНС за правовою підставою, теплові карти для нацпарків" {

            !docs docs
            !adrs adrs

            mobile = container "Мобільний застосунок" "Офлайн-карти й навігація, планування походу, створення маркерів перешкод, згода на передачу геолокації, сигнал SOS; фонова синхронізація" "Dart, Flutter (Android, iOS)" "Mobile"
            localDb = container "Локальне сховище пристрою" "Офлайн-пакети карт, трек поточного походу, черга несинхронізованих маркерів" "SQLite, MBTiles" "Database"
            web = container "Веб-кабінет" "Інтерфейс модератора, представника нацпарку й адміністратора: модерація, підписки, теплові карти, журнал аудиту" "TypeScript, React (SPA)" "Browser"

            api = container "Hike API" "Серверна логіка всіх прецедентів: автентифікація, походи й прогноз, маркери та інциденти, згода, SOS, підписки, аналітика" "Java 21, Spring Boot 3 (модульний моноліт)" {

                group "Шар представлення" {
                    security = component "Фільтр безпеки" "Перевіряє JWT і роль користувача для кожного запиту; видає токен після входу (UC-01)" "Spring Security, JWT"
                    sosController = component "Контролер SOS і згод" "REST-ендпоінти сигналу SOS, тимчасового дозволу та згоди на передачу геолокації" "Spring Web MVC"
                    mobileController = component "Контролер походів і маркерів" "REST-ендпоінти маршрутів, прогнозу, офлайн-пакетів і синхронізації маркерів для мобільного застосунку" "Spring Web MVC"
                    cabinetController = component "Контролер кабінету" "REST-ендпоінти модерації, підписок, теплових карт і журналу аудиту; приймає webhook платіжного шлюзу" "Spring Web MVC"
                }

                group "Шар застосунку й домену" {
                    sosService = component "КеруванняSOS" "Координує UC-10: реєстрація звернення, перевірка підстави, передача, аудит, закриття" "Spring Service"
                    legalService = component "СервісПравовоїПідстави" "Реалізує UC-11 і UC-09: перевіряє чинну згоду, запитує тимчасовий дозвіл, надає й відкликає згоду" "Spring Service"
                    incidentService = component "КеруванняІнцидентами" "Серверна частина UC-07 і UC-08: приймає маркери, групує їх в інциденти, модерація" "Spring Service"
                    planningService = component "Сервіс планування походів" "UC-03–UC-05: маршрути, офлайн-пакети, ML-прогноз часу з вагою спорядження й погодою" "Spring Service, ML-модель (ONNX Runtime)"
                    accountService = component "Сервіс облікових записів і підписок" "UC-01, UC-02: облікові записи, тарифи й підписки, перевірка доступу до аналітики (FR-14)" "Spring Service"
                    analyticsService = component "Сервіс аналітики й аудиту" "UC-12, UC-13: знеособлені теплові карти в межах юрисдикції парку, перегляд журналу аудиту" "Spring Service"
                }

                group "Шар інфраструктури (адаптери)" {
                    repositories = component "Репозиторії MySQL" "Реалізують ІРепозиторійSOS, ІРепозиторійПоходів, ІРепозиторійЗгод, ІРепозиторійІнцидентів, ІЖурналАудиту та репозиторії облікових записів і підписок (патерн Repository)" "Spring Data JPA, Hibernate"
                    photoAdapter = component "Адаптер сховища фото" "Зберігає фотодокази маркерів і видає посилання photo_url" "AWS SDK for Java (S3 API)"
                    dsnsAdapter = component "АдаптерІСДСНС" "Реалізує ІСлужбаЕкстреноїПередачі: формує повідомлення за регламентом ДСНС і викликає API ІС ДСНС (патерн Adapter)" "Spring RestClient"
                    pushAdapter = component "Адаптер push-сповіщень" "Реалізує ІСповіщенняКористувача через Firebase Cloud Messaging" "Firebase Admin SDK"
                    weatherAdapter = component "Адаптер погодного API" "Реалізує ІПогоднийСервіс: отримує метеодані OpenWeather (QR-07)" "Spring RestClient"
                    osmAdapter = component "Адаптер OpenStreetMap" "Реалізує ІКартографічнийСервіс: отримує дані маршрутів і рельєфу з OSM" "Spring RestClient"
                    paymentAdapter = component "Адаптер платіжного шлюзу" "Реалізує ІПлатіжнийСервіс: створює платежі Stripe і перевіряє підпис webhook" "Stripe Java SDK"
                }
            }

            db = container "База даних hike_monitoring" "16 таблиць, 3 представлення, 6 тригерів схеми ЛР № 4 (сховища D1–D8 ЛР № 3); журнал аудиту лише на додавання" "MySQL 8.0, InnoDB" "Database"
            photoStore = container "Сховище фото перешкод" "Фотодокази маркерів перешкод (FR-06); у БД зберігається лише посилання photo_url" "MinIO (S3-сумісне об'єктне сховище)" "Database"
        }

        # ---------- Рівень 1: системний контекст ----------
        tourist -> hike "Планує походи, навігує, надсилає сигнал SOS, керує згодою"
        guide -> hike "Повідомляє про перешкоди на стежках"
        moderator -> hike "Модерує інциденти перешкод"
        parkRep -> hike "Оформлює підписку, переглядає теплові карти"
        admin -> hike "Переглядає журнал аудиту передач"
        hike -> dsns "Передає SOS-повідомлення з координатами туриста"
        hike -> weather "Отримує метеодані для прогнозу"
        hike -> osm "Отримує картографічні й рельєфні дані"
        hike -> payment "Ініціює оплату підписки"
        payment -> hike "Повідомляє результат оплати"
        hike -> push "Надсилає сповіщення користувачам"
        pushToTourist = push -> tourist "Доставляє push-сповіщення"

        # ---------- Рівень 2: контейнери ----------
        tourist -> mobile "Планує похід, навігує, створює маркери, надсилає сигнал SOS"
        guide -> mobile "Створює маркери перешкод із фото"
        moderator -> web "Модерує інциденти перешкод"
        parkRep -> web "Оформлює підписку, переглядає теплові карти"
        admin -> web "Переглядає журнал аудиту"

        mobile -> localDb "Читає й записує офлайн-карти, трек і чергу маркерів" "SQL (SQLite)"
        mobile -> api "Викликає API: походи, згода, SOS; синхронізує маркери й трек" "JSON/HTTPS (TLS 1.3)"
        web -> api "Викликає API кабінету" "JSON/HTTPS (TLS 1.3)"
        api -> db "Читає й записує дані" "JDBC (протокол MySQL)"
        api -> photoStore "Зберігає й читає фото маркерів" "S3 API, HTTPS"
        api -> dsns "Передає SOS-повідомлення й отримує номер звернення" "JSON/HTTPS (TLS 1.3)"
        api -> weather "Запитує поточну погоду й прогноз для маршруту" "REST, JSON/HTTPS"
        api -> osm "Запитує дані маршрутів і рельєфу" "Overpass API, HTTPS"
        api -> payment "Створює платіж підписки" "REST, JSON/HTTPS"
        payment -> api "Надсилає подію про результат оплати" "Webhook, JSON/HTTPS"
        api -> push "Надсилає push-сповіщення" "FCM HTTP v1 API, HTTPS" "Async"
        push -> mobile "Доставляє push-сповіщення" "FCM" "Async"

        # ---------- Рівень 3: компоненти Hike API ----------
        mobile -> security "Надсилає запити з JWT" "JSON/HTTPS (TLS 1.3)"
        web -> security "Надсилає запити з JWT" "JSON/HTTPS (TLS 1.3)"
        payment -> cabinetController "Надсилає подію про результат оплати" "Webhook, JSON/HTTPS"

        security -> accountService "Перевіряє облікові дані під час входу" "Виклик Java-методу (у процесі)"
        security -> sosController "Передає автентифіковані запити SOS і згод" "Виклик Java-методу (у процесі)"
        security -> mobileController "Передає автентифіковані запити мобільного застосунку" "Виклик Java-методу (у процесі)"
        security -> cabinetController "Передає автентифіковані запити кабінету" "Виклик Java-методу (у процесі)"

        sosController -> sosService "Ініціює передачу SOS (надіслатиSOS)" "Виклик Java-методу (у процесі)"
        sosController -> legalService "Передає надання чи відкликання згоди й відповідь на запит дозволу" "Виклик Java-методу (у процесі)"
        mobileController -> planningService "Запитує маршрути, прогноз і офлайн-пакети" "Виклик Java-методу (у процесі)"
        mobileController -> incidentService "Передає синхронізовані маркери з фото" "Виклик Java-методу (у процесі)"
        cabinetController -> incidentService "Передає рішення модератора" "Виклик Java-методу (у процесі)"
        cabinetController -> accountService "Оформлює підписку, обробляє результат оплати" "Виклик Java-методу (у процесі)"
        cabinetController -> analyticsService "Запитує теплові карти й журнал аудиту" "Виклик Java-методу (у процесі)"

        sosService -> legalService "Підтверджує правову підставу передачі (UC-11)" "Виклик Java-методу (у процесі)"
        sosService -> repositories "Читає активний похід, зберігає звернення, додає запис аудиту" "Виклик Java-методу (у процесі)"
        sosService -> dsnsAdapter "Передає звернення через ІСлужбаЕкстреноїПередачі" "Виклик Java-методу (у процесі)"
        sosService -> pushAdapter "Сповіщає туриста про затримку чи передачу" "Виклик Java-методу (у процесі)"
        legalService -> repositories "Читає й зберігає згоди та тимчасові дозволи" "Виклик Java-методу (у процесі)"
        legalService -> pushAdapter "Запитує в туриста тимчасовий дозвіл" "Виклик Java-методу (у процесі)"
        incidentService -> repositories "Шукає найближчий інцидент, зберігає маркери й інциденти" "Виклик Java-методу (у процесі)"
        incidentService -> photoAdapter "Зберігає фотодоказ маркера" "Виклик Java-методу (у процесі)"
        incidentService -> pushAdapter "Сповіщає автора про реєстрацію й модерацію" "Виклик Java-методу (у процесі)"
        planningService -> repositories "Читає маршрути, зберігає походи й офлайн-пакети" "Виклик Java-методу (у процесі)"
        planningService -> osmAdapter "Отримує дані маршруту й рельєфу" "Виклик Java-методу (у процесі)"
        planningService -> weatherAdapter "Отримує метеодані для прогнозу" "Виклик Java-методу (у процесі)"
        accountService -> repositories "Читає облікові записи, тарифи й підписки" "Виклик Java-методу (у процесі)"
        accountService -> paymentAdapter "Створює платіж" "Виклик Java-методу (у процесі)"
        analyticsService -> repositories "Читає представлення v_heatmap_cell і v_audit_journal" "Виклик Java-методу (у процесі)"
        analyticsService -> accountService "Перевіряє активну підписку (FR-14)" "Виклик Java-методу (у процесі)"

        repositories -> db "Виконує SQL-запити" "JDBC (протокол MySQL)"
        photoAdapter -> photoStore "Завантажує й читає об'єкти фото" "S3 API, HTTPS"
        dsnsAdapter -> dsns "Передає SOS-повідомлення й отримує номер звернення" "JSON/HTTPS (TLS 1.3)"
        pushAdapter -> push "Надсилає push-сповіщення" "FCM HTTP v1 API, HTTPS" "Async"
        weatherAdapter -> weather "Запитує поточну погоду й прогноз" "REST, JSON/HTTPS"
        osmAdapter -> osm "Запитує дані маршрутів і рельєфу" "Overpass API, HTTPS"
        paymentAdapter -> payment "Створює платіж підписки" "REST, JSON/HTTPS"

        # ---------- Розгортання: середовище Production ----------
        production = deploymentEnvironment "Production" {

            deploymentNode "Смартфон користувача" "Особистий смартфон туриста чи гіда з GNSS-модулем" "Android 10+ / iOS 15+" {
                mobileInst = containerInstance mobile
                localDbInst = containerInstance localDb
            }

            deploymentNode "Комп'ютер працівника" "Робоче місце модератора, представника нацпарку чи адміністратора" "Windows / macOS" {
                deploymentNode "Веб-браузер" "Виконує односторінковий застосунок веб-кабінету" "Chrome, Firefox, Edge" {
                    webInst = containerInstance web
                }
            }

            deploymentNode "Хмарний регіон ЄС" "Дата-центр у ЄС: персональні дані й геолокація не залишають ЄС (CON-01, GDPR)" "Hetzner Cloud, Фалькенштайн (Німеччина)" {

                lb = infrastructureNode "Балансувальник навантаження" "Завершує TLS 1.3, роздає статичні файли веб-кабінету, розподіляє запити між екземплярами API, перевіряє їх стан" "nginx"

                deploymentNode "Сервер застосунку" "Віртуальний сервер; два екземпляри на різних фізичних хостах (QR-02)" "Ubuntu 24.04 LTS, Docker" {
                    instances 2
                    deploymentNode "Середовище виконання Java" "Docker-контейнер з JRE, у якому виконується Hike API" "Eclipse Temurin 21 (JRE)" {
                        apiInst = containerInstance api
                    }
                }

                deploymentNode "Сервер БД (основний)" "Приймає всі записи; передає зміни репліці асинхронною binlog-реплікацією" "Ubuntu 24.04 LTS" {
                    deploymentNode "СКБД" "Основний екземпляр MySQL" "MySQL 8.0 Community Server" {
                        dbPrimary = containerInstance db
                    }
                }

                deploymentNode "Сервер БД (репліка)" "Асинхронна репліка основного сервера; у разі відмови переводиться в основний режим" "Ubuntu 24.04 LTS" {
                    deploymentNode "СКБД" "Репліка MySQL лише для читання" "MySQL 8.0 Community Server" {
                        dbReplica = containerInstance db
                    }
                }

                deploymentNode "Сервер об'єктного сховища" "Віртуальний сервер з MinIO для фото перешкод" "Ubuntu 24.04 LTS, Docker" {
                    photoInst = containerInstance photoStore
                }
            }

            lb -> apiInst "Передає запити до працездатного екземпляра" "HTTP"
        }
    }

    views {

        systemContext hike "C1-Context" {
            title "Діаграма системного контексту ІС планування та моніторингу гірських походів"
            include *
            autoLayout lr
        }

        container hike "C2-Containers" {
            title "Діаграма контейнерів ІС планування та моніторингу гірських походів"
            include *
            exclude pushToTourist
        }

        component api "C3-Components" {
            title "Діаграма компонентів контейнера Hike API"
            include *
        }

        dynamic hike "Dynamic-UC10" {
            title "Динамічна діаграма UC-10 «Надіслати сигнал SOS» (рівень контейнерів)"
            tourist -> mobile "Активує сигнал SOS (ФормаSOS.активуватиSOS)"
            mobile -> api "Надсилає SOS-запит (надіслатиSOS)"
            api -> db "Читає активний похід і координати, зберігає SOS-звернення"
            api -> db "Перевіряє чинну згоду туриста (UC-11)"
            api -> dsns "Передає SOS-повідомлення й отримує номер звернення"
            api -> db "Позначає звернення переданим, додає запис аудиту, закриває звернення"
            api -> push "Надсилає сповіщення про передачу координат"
            push -> mobile "Доставляє push-сповіщення туристу"
        }

        deployment hike production "Deployment-Production" {
            title "Діаграма розгортання, середовище Production"
            include *
            autoLayout tb 250 200
        }

        terminology {
            person "Особа"
            softwareSystem "Програмна система"
            container "Контейнер"
            component "Компонент"
            deploymentNode "Вузол розгортання"
            infrastructureNode "Інфраструктурний вузол"
            relationship "Зв'язок"
        }

        styles {
            element "Element" {
                color #ffffff
            }
            element "Person" {
                shape Person
                background #08427b
            }
            element "Software System" {
                background #1168bd
            }
            element "External" {
                background #8b8b8b
            }
            element "Container" {
                background #438dd5
            }
            element "Mobile" {
                shape MobileDevicePortrait
            }
            element "Browser" {
                shape WebBrowser
            }
            element "Database" {
                shape Cylinder
            }
            element "Component" {
                background #b7d6f4
                color #000000
            }
            element "Infrastructure Node" {
                background #e5e5e5
                color #000000
            }
            element "Deployment Node" {
                background #ffffff
                color #000000
            }
            relationship "Relationship" {
                style dashed
            }
            relationship "Async" {
                style dotted
            }
        }
    }

    configuration {
        scope softwaresystem
    }

}
