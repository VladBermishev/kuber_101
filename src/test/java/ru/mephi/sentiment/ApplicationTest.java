package ru.mephi.sentiment;

import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;

class ApplicationTest {
    private final MockMvc mvc = MockMvcBuilders.standaloneSetup(new Application()).build();

    @Test
    void sentimentContract() throws Exception {
        check("hello", "positive");
        check("Ужасно!", "negative");
        check("обычный текст", "neutral");
        check("good, bad", "neutral");
        for (String invalid : new String[]{null, " ", "а".repeat(2001)}) {
            var request = get("/api/sentiment");
            if (invalid != null) request.param("text", invalid);
            assertEquals(400, mvc.perform(request).andReturn().getResponse().getStatus());
        }
    }

    private void check(String text, String expected) throws Exception {
        var response = mvc.perform(get("/api/sentiment").param("text", text))
                .andReturn().getResponse();
        assertEquals(200, response.getStatus());
        assertEquals("{\"sentiment\":\"" + expected + "\"}", response.getContentAsString());
        System.out.printf("%s -> %d %s%n", text, response.getStatus(), response.getContentAsString());
    }
}
