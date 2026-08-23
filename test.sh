#!/bin/bash

for file in ./examples/*.vel
do
    echo "Processing: $file"

    echo "Processing: $file" >> test.txt
    echo "Compiler output:" >> test.txt

    # Append compiler stdout and stderr
    ./velc -o tests/test "$file" &>> test.txt

    echo "" >> test.txt

    if [ -f "./tests/test" ]; then
        echo "Binary output:" >> test.txt

        # Append program stdout and stderr
        timeout 5 ./tests/test &>> test.txt

        rm ./tests/test
    fi

    echo "" >> test.txt
done
