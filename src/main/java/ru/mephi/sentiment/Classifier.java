package ru.mephi.sentiment;

import java.util.Locale;
import java.util.Set;
import java.util.regex.Pattern;

/** A deterministic bilingual baseline for short reviews. */
public final class Classifier {
    private static final Pattern WORD = Pattern.compile("\\p{L}+");
    private static final Set<String> POSITIVE = Set.of(
            "hello", "good", "great", "love", "happy", "привет", "отлично", "хорошо", "люблю");
    private static final Set<String> NEGATIVE = Set.of(
            "bad", "terrible", "hate", "sad", "ужасно", "плохо", "ненавижу");

    public static String predict(String text) {
        var words = WORD.matcher(text.toLowerCase(Locale.ROOT));
        int score = 0;
        while (words.find()) {
            String word = words.group();
            if (POSITIVE.contains(word)) score++;
            if (NEGATIVE.contains(word)) score--;
        }
        if (score > 0) return "positive";
        if (score < 0) return "negative";
        return "neutral";
    }
}
