# Introduction
This directory contains all the materials needed to do the practical activity on query execution

## Docker Environment

The docker environment is defined as a Docker compose running two containers:
- a Postgresql container
- a Pgadmin4 container

Run the services using the following command:
`docker compose up -d`

First connect to pgAdmin at the following address [http://localhost:8080](http://localhost:8080):
- username: admin@example.com
- password: adminpassword

Then register the PostgreSQL server:
- Host: postgres
- Port: 5432
- Username: admin
- Password: adminpassword
- Database: testidx_db

## Database Schema