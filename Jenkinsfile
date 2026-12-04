/*
 * Jenkins Pipeline для проекта task-manager-cicd.
 * Основа — Jenkinsfile из методического пособия (раздел 5.4).
 * Индивидуальное задание № 5: архивирование дополнительных
 * диагностических файлов при неуспешной сборке.
 */

/*
 * Сбор диагностического пакета. Вызывается из post { unsuccessful }.
 * Каждая команда выполняется с returnStatus: true, поэтому сбой при сборе
 * диагностики не маскирует исходную ошибку сборки.
 */
def collectDiagnostics() {
    def diag = env.DIAG_DIR

    // 1. Сводка: что, где и на каком этапе упало
    writeFile file: "${diag}/00-summary.txt", encoding: 'UTF-8', text: """\
ДИАГНОСТИЧЕСКИЙ ПАКЕТ НЕУСПЕШНОЙ СБОРКИ
=======================================
Задание (Job)        : ${env.JOB_NAME}
Номер сборки         : ${env.BUILD_NUMBER}
URL сборки           : ${env.BUILD_URL}
Итоговый статус      : ${currentBuild.currentResult}
Этап с ошибкой       : ${env.FAILED_STAGE ?: 'не определён (ошибка вне этапов)'}
Узел (Agent)         : ${env.NODE_NAME}
Рабочий каталог      : ${env.WORKSPACE}
Ветка                : ${env.GIT_BRANCH ?: 'н/д'}
Коммит               : ${env.GIT_COMMIT ?: 'н/д'}
Длительность, мс     : ${currentBuild.duration}
SIMULATE_FAILURE     : ${params.SIMULATE_FAILURE}

Содержимое пакета:
  00-summary.txt        - эта сводка
  01-environment.txt    - переменные окружения агента (без секретов)
  02-toolchain.txt      - версии Java, Maven, Git на агенте
  03-git-info.txt       - последние коммиты и изменения
  04-maven-errors.txt   - строки [ERROR] и итоги тестов из журнала Maven
  05-failed-tests.txt   - отчёты тестов с ошибками (Failure/Error)
  06-target-files.txt   - содержимое каталога target
  maven-build.log       - полный журнал mvn clean verify
  surefire-reports/     - отчёты модульных тестов (txt, xml, output, dumpstream)
  failsafe-reports/     - отчёты интеграционных тестов
  jvm-crash/            - файлы аварийного завершения JVM (если были)
"""

    // 2-7. Окружение, инструменты, Git, ошибки Maven, упавшие тесты, файлы
    bat(returnStatus: true, script: """
        @echo off
        set D=${diag}

        rem ---- 01: agent environment (selected variables only, no secrets)
        (
          echo DATE=%DATE% %TIME%
          echo COMPUTERNAME=%COMPUTERNAME%
          echo USERNAME=%USERNAME%
          echo NODE_NAME=%NODE_NAME%
          echo NODE_LABELS=%NODE_LABELS%
          echo EXECUTOR_NUMBER=%EXECUTOR_NUMBER%
          echo WORKSPACE=%WORKSPACE%
          echo JAVA_HOME=%JAVA_HOME%
          echo MAVEN_HOME=%MAVEN_HOME%
          echo PATH=%PATH%
        ) > %D%\\01-environment.txt

        rem ---- 02: tool versions
        java -version > %D%\\02-toolchain.txt 2>&1
        echo. >> %D%\\02-toolchain.txt
        call mvn -version >> %D%\\02-toolchain.txt 2>&1
        echo. >> %D%\\02-toolchain.txt
        git --version >> %D%\\02-toolchain.txt 2>&1

        rem ---- 03: git state
        git log -5 --pretty=format:"%%h | %%an | %%ad | %%s" --date=iso > %D%\\03-git-info.txt 2>&1
        echo. >> %D%\\03-git-info.txt
        echo ---- git status ---- >> %D%\\03-git-info.txt
        git status >> %D%\\03-git-info.txt 2>&1
        echo ---- git show --stat HEAD ---- >> %D%\\03-git-info.txt
        git show --stat HEAD >> %D%\\03-git-info.txt 2>&1

        rem ---- 04: errors and test totals from the Maven log
        if exist %D%\\maven-build.log (
          findstr /n /l /c:"[ERROR]" /c:"Tests run:" /c:"BUILD FAILURE" /c:"COMPILATION ERROR" %D%\\maven-build.log > %D%\\04-maven-errors.txt
        ) else (
          echo Maven log not found: the build failed before stage Build and Verify. > %D%\\04-maven-errors.txt
        )

        rem ---- 05: test reports that contain a failure or an error
        echo Report files with failed tests: > %D%\\05-failed-tests.txt
        if exist target\\surefire-reports findstr /m /l /c:"<failure" /c:"<error" target\\surefire-reports\\TEST-*.xml >> %D%\\05-failed-tests.txt 2>nul
        if exist target\\failsafe-reports findstr /m /l /c:"<failure" /c:"<error" target\\failsafe-reports\\TEST-*.xml >> %D%\\05-failed-tests.txt 2>nul
        echo. >> %D%\\05-failed-tests.txt
        echo Short text reports: >> %D%\\05-failed-tests.txt
        if exist target\\surefire-reports type target\\surefire-reports\\*.txt >> %D%\\05-failed-tests.txt 2>nul
        if exist target\\failsafe-reports type target\\failsafe-reports\\*.txt >> %D%\\05-failed-tests.txt 2>nul

        rem ---- 06: files present in target
        if exist target (
          dir /s /b target > %D%\\06-target-files.txt
        ) else (
          echo Directory target does not exist. > %D%\\06-target-files.txt
        )

        rem ---- copies of raw reports and JVM crash files
        if exist target\\surefire-reports xcopy /e /i /y /q target\\surefire-reports %D%\\surefire-reports > nul
        if exist target\\failsafe-reports xcopy /e /i /y /q target\\failsafe-reports %D%\\failsafe-reports > nul
        if exist hs_err_pid*.log (mkdir %D%\\jvm-crash 2>nul & copy /y hs_err_pid*.log %D%\\jvm-crash\\ > nul)
        if exist target\\*.dumpstream (mkdir %D%\\jvm-crash 2>nul & copy /y target\\*.dumpstream %D%\\jvm-crash\\ > nul)
        exit /b 0
    """)

    // 8. Один ZIP-архив для удобного скачивания
    powershell(returnStatus: true, script: """
        Compress-Archive -Path '${diag}\\*' -DestinationPath 'diagnostics-build-${env.BUILD_NUMBER}.zip' -Force
    """)
}

pipeline {
    /*
     * Конвейер выполняется на Windows Agent с меткой windows-java21-agent.
     */
    agent {
        label 'windows-java21-agent'
    }

    /*
     * Параметр для демонстрации задания: принудительный сбой
     * после сборки и тестов без изменения исходного кода.
     */
    parameters {
        booleanParam(
            name: 'SIMULATE_FAILURE',
            defaultValue: false,
            description: 'Учебный сбой после тестов: проверка формирования диагностического пакета'
        )
    }

    options {
        timestamps()
        disableConcurrentBuilds()
        buildDiscarder(logRotator(numToKeepStr: '20'))
    }

    environment {
        DIAG_DIR = 'ci-diagnostics'
        JAR_NAME = 'task-manager-cicd-1.0.0.jar'
    }

    stages {
        /*
         * Этап 1. Получение исходного кода и подготовка каталога диагностики.
         */
        stage('Checkout') {
            steps {
                echo 'Получение исходного кода из Git'
                script {
                    def scmVars = checkout scm
                    env.GIT_COMMIT = scmVars.GIT_COMMIT
                    env.GIT_BRANCH = scmVars.GIT_BRANCH
                }
                // Удаляем диагностику прошлых запусков, чтобы не смешивать результаты
                bat """
                    if exist ${env.DIAG_DIR} rmdir /s /q ${env.DIAG_DIR}
                    if exist diagnostics-build-*.zip del /q diagnostics-build-*.zip
                    mkdir ${env.DIAG_DIR}
                """
            }
            post { failure { script { env.FAILED_STAGE = env.STAGE_NAME } } }
        }

        /*
         * Этап 2. Проверка программного окружения агента.
         */
        stage('Toolchain') {
            steps {
                echo 'Проверка Java'
                bat 'java -version'
                echo 'Проверка Maven'
                bat 'mvn -version'
                echo 'Проверка Git'
                bat 'git --version'
            }
            post { failure { script { env.FAILED_STAGE = env.STAGE_NAME } } }
        }

        /*
         * Этап 3. Сборка, модульные и интеграционные тесты.
         * Вывод Maven сохраняется в файл (для диагностики) и затем
         * печатается в Console Output. Код возврата Maven сохраняется.
         */
        stage('Build and Verify') {
            steps {
                echo 'Запуск полной проверки проекта'
                bat """
                    call mvn -B -ntp clean verify > ${env.DIAG_DIR}\\maven-build.log 2>&1
                    set MVN_EXIT=%ERRORLEVEL%
                    type ${env.DIAG_DIR}\\maven-build.log
                    exit /b %MVN_EXIT%
                """
            }
            post { failure { script { env.FAILED_STAGE = env.STAGE_NAME } } }
        }

        /*
         * Этап 4. Формирование дополнительных отчётов.
         */
        stage('Generate Reports') {
            steps {
                echo 'Формирование HTML-отчёта Surefire'
                bat 'mvn -B -ntp surefire-report:report-only'
                echo 'Формирование HTML-отчёта JaCoCo'
                bat 'mvn -B -ntp jacoco:report'
            }
            post { failure { script { env.FAILED_STAGE = env.STAGE_NAME } } }
        }

        /*
         * Этап 5 (только при SIMULATE_FAILURE = true). Учебный сбой.
         */
        stage('Simulated Failure') {
            when {
                expression { params.SIMULATE_FAILURE }
            }
            steps {
                error('Учебный сбой: SIMULATE_FAILURE = true. Проверьте архив диагностики.')
            }
            post { failure { script { env.FAILED_STAGE = env.STAGE_NAME } } }
        }
    }

    post {
        /*
         * Всегда: публикация результатов тестов и основных отчётов.
         */
        always {
            junit(
                allowEmptyResults: true,
                testResults: 'target/surefire-reports/TEST-*.xml,target/failsafe-reports/TEST-*.xml'
            )
            archiveArtifacts(
                artifacts: 'target/surefire-reports/**,target/failsafe-reports/**,target/site/**,target/reports/**',
                allowEmptyArchive: true
            )
        }

        /*
         * Успех: архивируется только JAR, диагностика не нужна.
         */
        success {
            archiveArtifacts(
                artifacts: "target/${env.JAR_NAME}",
                fingerprint: true
            )
            echo 'Сборка успешна: диагностический пакет не формируется.'
        }

        failure {
            echo 'Pipeline завершился с ошибкой (FAILURE).'
        }

        unstable {
            echo 'Pipeline имеет статус UNSTABLE.'
        }

        aborted {
            echo 'Pipeline прерван (ABORTED).'
        }

        /*
         * Индивидуальное задание № 5.
         * unsuccessful = FAILURE, UNSTABLE или ABORTED.
         * Собираем и архивируем диагностический пакет.
         */
        unsuccessful {
            echo "Сборка неуспешна (${currentBuild.currentResult}), этап: ${env.FAILED_STAGE ?: 'не определён'}."
            echo 'Формирование диагностического пакета...'
            script {
                collectDiagnostics()
            }
            archiveArtifacts(
                artifacts: "${env.DIAG_DIR}/**,diagnostics-build-*.zip",
                allowEmptyArchive: true,
                fingerprint: true
            )
            echo "Диагностика сохранена: Build Artifacts -> ${env.DIAG_DIR}/ и diagnostics-build-${env.BUILD_NUMBER}.zip"
        }
    }
}
