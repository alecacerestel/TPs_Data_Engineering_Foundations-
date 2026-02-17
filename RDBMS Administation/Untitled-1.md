1. preparing the docker enrivorment:
    docker run -it -p 5433:5432 --name postgresql-lab alpine:latest /bin/sh

    after I update the info
        apk update
        apk search postgres
        apk add bash
        apk add postgresql17
 now I change to the bash shell where I start the postgres server
        bash
        from the "bash" I verify the postgres version
        postgres --version

current enviroment status: 
    container : alpine linux , name : postgresql-lab
    port mapping : 5433:5432
    Shell: bash
    db: postgresql 17 installed but not started yet

2. Running the Postgresql server
    create the directory for the ownership: 
        mkdir -p /usr/local/pgsql/data/
    change the ownership to the postgres server
        chown --recursive postgres:postgres /usr/local/pgsql/data/
    verify the ownership
        ls -la /usr/local/pgsql/data/

    now lets change to the postgres user
        su - postgres
        where are connected as "postgres" user. Now we need to initialize the database cluster
        initdb -D /usr/local/pgsql/data
        now lets check the content of the data directory
        ls -la /usr/local/pgsql/data/

        we can see all the keys, important keys:
            postgresql.conf - Contains server parameters
            pg_hba.conf - Describes connection rules
            base/ directory - Stores the databases (one per OID directory)

        we check the content of one:
        ls -la /usr/local/pgsql/data/base

        Start the postgresql server
            postgres -D /usr/local/pgsql/data   (we are still in the docker container)

            FATAL:  could not create lock file "/run/postgresql/.s.PGSQL.5432.lock": No such file or directory
            so we need to create the file cause the file doesnt exist
                exit  (to exit from the postgres user to root)

                What happened and the fix:
                    The Problem: PostgreSQL tried to create a lock file /run/postgresql/.s.PGSQL.5432.lock but the directory /run/postgresql/ didn't exist.
                    Permission Issue: As the postgres user, you couldn't create the directory because /run is owned by root.
                    Your Solution: You switched back to root and ran PostgreSQL as root, which worked because root has permissions to create the socket file.

                right now:
                    postgres is Running
                    IPV6 address: ::1 port 5432
                    IPV4 address: 127.0.0.1 port 5432
                    listening on Unix socket "/run/postgresql/.s.PGSQL.5432

                now we create a new terminal to connect. to connect to the container: 
                docker exec -it postgresql-lab bash and we change to postgres user
                su - postgres

3. client connection
                psql -h localhost -p 5432 -U postgres -l        

            our outpu is a table with the following columns:
                Name |  Owner   | Encoding | localle provider | Collate | Ctype |Locale |ICU Rules| Access privileges    

                the goal is to make your database available through the network
                El texto dice: "configure the postgresql server to accept TCP/IP connection". Por defecto, Postgres solo escucha en "localhost" (127.0.0.1). Para que te puedas conectar desde fuera, hay que cambiar dos archivos de configuración:

                modify postgresql.conf to listen all

                echo "listen_addresses = '*'" >> /usr/local/pgsql/data/postgresql.conf

                modify pg_hba.conf to accept all ip addresses. 
                este archivo controla "quién" tiene permiso de entrar. Necesitamos permitir conexiones desde cualquier IP (0.0.0.0/0). Ejecuta este comando para agregar la regla de "confianza" (trust) al final del archivo:

                echo "host    all             all             0.0.0.0/0            trust" >> /usr/local/pgsql/data/pg_hba.conf


                now we need to restart the postgres server
                    pkill postgres

                we launch again the postgres server
                    postgres -D /usr/local/pgsql/data > /tmp/logfile 2>&1 &

                we see the log
                    cat /tmp/logfile

4. Handling users and security access
        createuser --createdb --no-login creator
        createuser --login logger

        psql 

        CREATE ROLE alice LOGIN PASSWORD 'alice123';
        CREATE ROLE bob LOGIN PASSWORD 'bob123';
        CREATE DATABASE rights_demo OWNER alice;

        ALTER TABLE employees OWNER TO alice;

        what bob can do?
        \c rights_demo bob

        nothing :(

        what alice can do?
        \c rights_demo alice

        GRANT SELECT ON employees TO bob;

        SELECT * FROM employees;
        
        REVOKE ALL PRIVILEGES ON employees FROM bob;