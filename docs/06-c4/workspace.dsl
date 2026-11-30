workspace "Система автоматического тестирования" "Учебная модель" {

    model {
        dev = person "Разработчик" "Запускает тесты и смотрит отчёты"
        qa = person "Тестировщик" "Разбирает падения, ведёт карантин"
        admin = person "Администратор CI" "Настраивает интеграцию и политики"

        ci = softwareSystem "CI-сервер" "GitHub Actions / GitLab CI" "Внешняя"
        repo = softwareSystem "Репозиторий с кодом" "Исходники и тесты" "Внешняя"
        notify = softwareSystem "Система уведомлений" "Slack / e-mail" "Внешняя"

        ats = softwareSystem "Система автоматического тестирования" {
            spa = container "Веб-интерфейс" "Запуск прогонов, отчёты" "React"
            api = container "Runner API" "Оркестрация прогонов" "Kotlin, Spring Boot" {
                runCtrl = component "RunController" "REST-эндпоинты" "Spring MVC"
                runSvc = component "RunService" "Оркестрация прогона, статусы" "Kotlin"
                suiteSvc = component "SuiteService" "Наборы тестов, карантин" "Kotlin"
                flakyPolicy = component "FlakyPolicy" "Индекс нестабильности" "Kotlin"
                ciAdapter = component "CIAdapter" "Интеграция с CI" "Kotlin"
                repoComp = component "JPA Repositories" "Доступ к БД" "Spring Data"
                eventPub = component "EventPublisher" "Публикация событий" "Kotlin"
            }
            exec = container "TestExecutor" "Выполнение тестов" "Kotlin"
            worker = container "Планировщик" "Прогоны по расписанию" "Kotlin"
            db = container "БД прогонов" "Проекты, прогоны, результаты" "PostgreSQL" "Database"
            search = container "Поисковый индекс" "История и логи" "OpenSearch" "Database"
            bus = container "Очередь событий" "Доменные события" "RabbitMQ" "Queue"
        }

        // Взаимодействия между актёрами и контейнерами
        dev -> spa "Пользуется" "HTTPS"
        qa -> spa "Пользуется" "HTTPS"
        admin -> spa "Пользуется" "HTTPS"
        spa -> api "Вызывает" "JSON/HTTPS"
        api -> db "Читает и пишет" "JDBC"
        api -> search "Ищет" "HTTP"
        api -> bus "Публикует события" "AMQP"
        bus -> exec "Доставляет задания" "AMQP"
        exec -> db "Пишет результаты" "JDBC"
        exec -> repo "Забирает тесты" "Git/HTTPS"
        api -> ci "Запрашивает артефакты" "HTTPS"
        bus -> worker "Доставляет события" "AMQP"
        worker -> db "Читает историю" "JDBC"
        worker -> notify "Шлёт уведомления" "HTTPS"
        
        // Связь, необходимая для динамического вида (возврат результатов)
        exec -> api "Возвращает результаты" "JSON/HTTPS" 

        // Взаимодействия внутри контейнера Runner API (Level 3)
        spa -> runCtrl "POST /runs" "JSON/HTTPS"
        runCtrl -> runSvc "вызывает"
        runSvc -> suiteSvc "использует"
        runSvc -> flakyPolicy "использует"
        runSvc -> ciAdapter "запрашивает артефакты"
        ciAdapter -> ci "HTTPS"
        runSvc -> repoComp "использует"
        repoComp -> db "читает и пишет" "JDBC"
        runSvc -> eventPub "публикует RunCompleted"
        eventPub -> bus "AMQP"
    }

    views {
        // Уровень 1
        systemContext ats "Context" {
            include *
            autolayout lr
        }
        
        // Уровень 2
        container ats "Containers" {
            include *
            autolayout lr
        }
        
        // Уровень 3
        component api "Components" {
            include *
            autolayout lr
        }
        
        // Динамический вид (сценарий)
        dynamic ats "RunFlow" {
            dev -> spa "Запускает набор regression"
            spa -> api "POST /runs" "JSON/HTTPS"
            api -> db "INSERT run (Выполняется)"
            api -> ci "Запрашивает артефакты сборки"
            api -> bus "Публикует RunStarted"
            bus -> exec "Доставляет задание"
            exec -> db "INSERT result (по каждому тесту)"
            exec -> api "Возвращает результаты"
            api -> db "UPDATE run (Завершён)"
            api -> spa "Отчёт готов"
        }
        
        // theme default  <-- Закомментировано, чтобы избежать ошибки сети
    }
}