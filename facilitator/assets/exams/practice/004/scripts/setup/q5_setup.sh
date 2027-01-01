#!/bin/bash
# Question 5: Repair a job that only fails in cron

practice-machines start server01
docker exec -i server01 bash -s <<'EOF'
mkdir -p /opt/stock/bin /home/admin/reports
cat > /opt/stock/bin/stockctl <<'END'
#!/bin/bash
echo 'paper 120'
echo 'pens 48'
END
cat > /usr/local/bin/stock-report <<'END'
#!/bin/bash
# Prints the stock of today
echo "Stock on $(date +%F)"
stockctl list || exit 1
echo 'End of report'
END
chmod 755 /opt/stock/bin/stockctl /usr/local/bin/stock-report
echo 'export PATH=$PATH:/opt/stock/bin' | tee -a /home/admin/.bashrc >> /home/admin/.profile
chown -R admin: /home/admin
echo '* * * * * /usr/local/bin/stock-report > /home/admin/reports/stock-$(date +%F).txt 2>> /home/admin/reports/errors.log' | crontab -u admin -
EOF
