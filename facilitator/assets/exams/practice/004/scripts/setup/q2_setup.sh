#!/bin/bash
# Question 2: Create an account for deployments

practice-machines start server01
docker exec server01 groupadd -g 2400 release
