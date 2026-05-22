#!/usr/bin/env bash

## App and Test Suite Paths
APK_PATH=./WikipediaSample.apk
TEST_ZIP_PATH=./SAMPLE_ANDROID_TEST.zip

## Helper Functions

upload_percy_screenshots() {
    screenshot_dir="$1"

    # Upload to Percy - Snapshot name will be same as file named, with extension removed
    npx percy upload --verbose --strip-extensions "$screenshot_dir"
}

extract_screenshots() {
    zip_file="$1"
    extract_dir="${zip_file%.zip}"

    # If the Screenshots zip was extracted successfully, upload all extracted images to Percy
    if unzip -o -d "$extract_dir" "$zip_file"; then
        upload_percy_screenshots "$extract_dir"
    fi
}

download_screenshots() {
    screenshots_zip_url="$1"
    device_name="$2"
    test_case_name="$3"
    session_id="$4"

    # If the Screenshots zip URL was provided, download and extract them for upload to Percy
    if [ -n "$screenshots_zip_url" ] && [ "$screenshots_zip_url" != "null" ]; then
        s_device_name=$(echo "$device_name" | sed 's/[^a-zA-Z0-9._-]/_/g')
        s_test_case_name=$(echo "$test_case_name" | sed 's/[^a-zA-Z0-9._-]/_/g')
        s_session_id=$(echo "$session_id" | sed 's/[^a-zA-Z0-9._-]/_/g')
        zip_file="screens-${s_device_name}-${s_test_case_name}-${s_session_id}.zip"
        curl -u "$BROWSERSTACK_USERNAME:$BROWSERSTACK_ACCESS_KEY" -o "$zip_file" --request GET --url "$screenshots_zip_url"
        extract_screenshots "$zip_file"
    fi
}

process_test_case() {
    test_case="$1"
    test_case_name=$(echo "$test_case" | jq -r '.name')
    echo "            Test Name: $test_case_name"
    screenshots_zip_url=$(echo "$test_case" | jq -r '.screenshots')
    echo "            screenshots_zip_url: $screenshots_zip_url"

    # Download the zip file containing the Maestro screenshots
    download_screenshots "$screenshots_zip_url" "$device_name" "$test_case_name" "$session_id"
}

process_test_class() {
    test_class_data="$1"
    test_class_name=$(echo "$test_class_data" | jq -r '.class')
    echo "        Test Class: $test_class_name"

    # Iterate over each Test Case executed inside the Test Class
    echo "$test_class_data" | jq -c -r '.testcases[]' | while read -r test_case; do
        process_test_case "$test_case"
    done
}

process_session() {
    session_id="$1"
    echo "    Session: $session_id"
    session_api_response=$(curl --no-progress-meter -u "$BROWSERSTACK_USERNAME:$BROWSERSTACK_ACCESS_KEY" -X GET "https://api.browserstack.com/app-automate/maestro/v2/builds/$build_id/sessions/$session_id")
    
    # Iterate over each Test Class executed in the session
    echo "$session_api_response" | jq -c -r '.testcases.data[]' | while read -r test_class_data; do
        process_test_class "$test_class_data"
    done
}

process_device() {
    device="$1"
    device_name=$(echo "$device" | jq -r '.device')
    echo "Processing Screenshots from Device: $device_name"

    # Iterate over each session executed on the device
    echo "$device" | jq -c -r '.sessions[] | .id' | while read -r session_id; do
        process_session "$session_id"
    done
}

set -e


#-1 upload app
upload_app=$(curl --no-progress-meter -u "$BROWSERSTACK_USERNAME:$BROWSERSTACK_ACCESS_KEY" -X POST "https://api-cloud.browserstack.com/app-automate/maestro/v2/app" -F file=@$APK_PATH)
app_url=$(echo $upload_app | jq -r .app_url)

echo "app_url: $app_url"


#-2 upload test
upload_test=$(curl --no-progress-meter -u "$BROWSERSTACK_USERNAME:$BROWSERSTACK_ACCESS_KEY" -X POST "https://api-cloud.browserstack.com/app-automate/maestro/v2/test-suite" -F "file=@$TEST_ZIP_PATH")
test_url=$(echo $upload_test | jq -r .test_suite_url)

echo "$upload_test"
echo "test_url: $test_url"


#-3 trigger test
browserstack_build_request=$(cat <<EOF
{
    "devices": [
        "Google Pixel 6-12.0"
    ],
    "app": "$app_url",
    "testSuite": "$test_url",
    "debug": "true",
    "project": "BrowserStack Maestro Samples",
    "build": "BrowserStack Maestro Sample Android Build",
    "maestroVersion": "latest" 
}
EOF
)
echo "$browserstack_build_request"
trigger_tests=$(curl --no-progress-meter -u "$BROWSERSTACK_USERNAME:$BROWSERSTACK_ACCESS_KEY" \
    -X POST "https://api-cloud.browserstack.com/app-automate/maestro/v2/android/build" \
    -d "$browserstack_build_request" \
    -H "Content-Type: application/json")
build_id=$(echo $trigger_tests | jq -r .build_id)

#echo "trigger_tests: $trigger_tests"
echo "build_id: $build_id"


#-4 wait for tests to finish, checking every 30 secs until timeout of 1800 secs (30mins)
end=$((SECONDS+1800))
exit_code=1
status="not run"
while true
do 
    if [ $SECONDS -gt $end ]; then
        echo " - Timeout for Test RUN!"
        break
    fi

    status=$( curl --no-progress-meter -u "$BROWSERSTACK_USERNAME:$BROWSERSTACK_ACCESS_KEY" -X GET "https://api-cloud.browserstack.com/app-automate/maestro/v2/builds/$build_id" | jq -r .status )
    if [ "$status" == "running" ]; then
        echo " - Still running, waiting . . ."
        sleep 30;
    elif [ "$status" == "passed" ]; then
        exit_code=0
        break
    else
        echo "Non-passing status: $status"
        break
    fi
done


test_result_url="https://app-automate.browserstack.com/dashboard/v2/builds/$build_id"
echo "status: $status"
echo "Check the test result from Browserstack:  - $test_result_url"

build_response=$( curl --no-progress-meter -u "$BROWSERSTACK_USERNAME:$BROWSERSTACK_ACCESS_KEY" -X GET "https://api-cloud.browserstack.com/app-automate/maestro/v2/builds/$build_id")


## Percy Screenshot Upload - Uploads ALL screenshots, for all devices, sessions, and test flows

# Waiting 2 minutes, for screenshot zip files to become available

echo "Waiting for screenshot zip files to become available..."
sleep 300;

echo "$build_response" | jq -c -r '.devices[]' | while read -r device; do
    process_device "$device"
done

exit $exit_code




