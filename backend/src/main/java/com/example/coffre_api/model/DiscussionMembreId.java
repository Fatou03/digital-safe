package com.example.coffre_api.model;

import lombok.Getter;
import lombok.Setter;
import java.io.Serializable;
import java.util.UUID;
import java.util.Objects;

@Getter
@Setter
public class DiscussionMembreId implements Serializable {
    private Discussion discussion;
    private UUID utilisateurId;

    @Override
    public boolean equals(Object o) {
        if (this == o) return true;
        if (o == null || getClass() != o.getClass()) return false;
        DiscussionMembreId that = (DiscussionMembreId) o;
        return Objects.equals(discussion, that.discussion) && 
               Objects.equals(utilisateurId, that.utilisateurId);
    }

    @Override
    public int hashCode() {
        return Objects.hash(discussion, utilisateurId);
    }
}
