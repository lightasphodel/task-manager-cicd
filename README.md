# task-manager-cicd

Учебное REST-приложение управления задачами (Spring Boot 3.5, Java 21)
для лабораторных работ по Jenkins Pipeline и GitHub Actions.

Сборка и все тесты (14 модульных + 11 интеграционных):

    mvn -B -ntp clean verify

Файлы CI:

- Jenkinsfile — Jenkins, часть 1, индивидуальное задание № 5
  (архивирование диагностических файлов при неуспешной сборке);
- ci/Jenkinsfile.base — базовый Jenkinsfile из методического пособия;
- ci/Jenkinsfile.main-only — Jenkins, часть 2: локальная отладка задания № 5
  (дополнительный этап только для ветки main);
- .github/workflows/ci.yml — GitHub Actions, часть 2: Job verify +
  Job main-release-candidate, который запускается только для ветки main;
- scripts/release-check.ps1 — общая проверка релиз-кандидата
  (SHA-256 JAR + smoke test REST API), используется и в Jenkins, и в GitHub Actions.

PR check: feature/task-priority -> main
