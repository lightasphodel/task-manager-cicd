@echo off
REM Create the local bare repository D:\repos\task-manager-cicd.git and push branch main.
REM Run this file from the project folder.

if not exist D:\repos md D:\repos
if not exist D:\repos\task-manager-cicd.git git init --bare D:\repos\task-manager-cicd.git

git init
git remote remove origin 2> nul
git remote add origin file:///D:/repos/task-manager-cicd.git
git add .
git commit -m "Add task-manager-cicd project with Jenkins pipeline (individual task 5)"
git branch -M main
git push -u origin main
echo.
echo Done. Repository: file:///D:/repos/task-manager-cicd.git
pause
