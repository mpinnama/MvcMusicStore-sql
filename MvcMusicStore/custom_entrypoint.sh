MAIN_BINARY_NAME='MvcMusicStore'
DB_TEST_EXECUTABLE='ATXTransformStratusDBConnectivity'
DEPLOY_DIR=/app
LOG_DIR=/var/log/$MAIN_BINARY_NAME
DATABASE_CONFIGS='MusicStoreEntities;atx-tgt-10-150-10-99.cluster-ctxprr5mvquo.us-east-1.rds.amazonaws.com;postgres;arn:aws:secretsmanager:us-east-1:326069864579:secret:atx-db-modernization-atx-db-modernization-src-target-WEnL7n;5432'

mkdir -p $LOG_DIR

# Run database connectivity tests
DB_TEST_LOG=$LOG_DIR/db_connectivity_test.log
TEST_DB_DIR=$DEPLOY_DIR/test_db_publish
DB_TEST_FAILED=0
if [ -d "$TEST_DB_DIR" ]; then
    cd $TEST_DB_DIR
    TEST_COMMAND="./$DB_TEST_EXECUTABLE"
    
    if [ -f "$DB_TEST_EXECUTABLE" ]; then
        chmod +x $DB_TEST_EXECUTABLE
        # Parse and test each database configuration
        IFS='|' read -ra DB_CONFIG_ARRAY <<< "$DATABASE_CONFIGS"
        for db_config in "${DB_CONFIG_ARRAY[@]}"; do
            if [ -n "$db_config" ]; then
                echo "Testing database configuration: $db_config" | tee -a $DB_TEST_LOG
                IFS=';' read -r var_name db_endpoint db_name secrets_arn db_port <<< "$db_config"
                echo "Running test: $TEST_COMMAND --db-endpoint $db_endpoint --db-name $db_name --secrets-arn \"$secrets_arn\" --db-port $db_port" | tee -a $DB_TEST_LOG
                $TEST_COMMAND --db-endpoint $db_endpoint --db-name $db_name --secrets-arn "$secrets_arn" --db-port $db_port 2>&1 | tee -a $DB_TEST_LOG
                export ConnectionStrings__$var_name=$($TEST_COMMAND --db-endpoint $db_endpoint --db-name $db_name --secrets-arn "$secrets_arn" --db-port $db_port --print-dbcs)
                TEST_EXIT_CODE=${PIPESTATUS[0]}
                if [ $TEST_EXIT_CODE -eq 0 ]; then
                    echo "✓ Database connectivity test passed for $db_endpoint" | tee -a $DB_TEST_LOG
                else
                    echo "✗ Database connectivity test failed for $db_endpoint" | tee -a $DB_TEST_LOG
                    DB_TEST_FAILED=1
                fi
            fi
        done
    else
        echo "Warning: $DB_TEST_EXECUTABLE not found, skipping database connectivity test" | tee -a $DB_TEST_LOG
        ls -la
    fi
    cd $DEPLOY_DIR
else
    echo "Warning: test_db_publish directory not found, skipping database connectivity test" | tee -a $DB_TEST_LOG
fi

if [ $DB_TEST_FAILED -eq 1 ]; then
    echo "Database connectivity tests failed"
    exit 1
fi

# Execute main binary
echo "Executing $DEPLOY_DIR/$MAIN_BINARY_NAME"
ls -al $DEPLOY_DIR/$MAIN_BINARY_NAME
exec $DEPLOY_DIR/$MAIN_BINARY_NAME