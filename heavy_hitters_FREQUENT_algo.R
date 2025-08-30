# We first try out the well used FREQUENT algo
# Maintain K buckets -- if you want to find item occuring with a freq of at least N / K from a streamt of N elements

# Each iter : If item already exists in some bucket, increment its count by 1
# If item does not exist and all buckets not occupied, add item to an unoccupied bucket and set its count to 1
# If all buckets filled - decrement count by 1 for all buckets and empty all buckets with a count 0

# Note : Here we are not looking at finding, w.h.p, the items that occur at least N/K times ; we want to reliably estimate top K ; so there is a difference
# 

require(dplyr)

set.seed(10101)

set_data_params <- function() {
    N <<- 200000
    K <<- 40
    maxval <<- 100
}

gen_data_stream <- function(N) {

# for simplicity, get distinct elements
#    data_stream <- sample(maxval, N, replace = T) # to ensure multiples exist!
  
    # a data stream that actually simulates real data in terms of there being some heavy hitters
  
    random_frac <- 0.01

    N_rand <- round(random_frac*N)
    
    # say there are M heavy hitters
    
    M <- 20
    
    sample1 <- sample(M, (N-N_rand), replace = T) # sample from 1-20 N-N_rand numbers
    sample2 <- sample(100, N_rand, replace = T) # the rest a random sample
    
    data_stream <- c(sample1, sample2)
    
    return(data_stream)

}

gen_data_stream_counts <- function(data_stream) {

    data_stream_t <- tibble(val = data_stream)

    # counts
    data_stream_t_counts <- data_stream_t %>%
    group_by(val) %>%
    summarise(n = n()) %>%
    arrange(desc(n)) %>%
      mutate(val_rank = c(1:nrow(data_stream_t_counts)))
  
    return(data_stream_t_counts)
}

compute_heavy_hitters <- function(data_stream, N, K) {

    reservoir <- numeric(length = K)
    reservoir_position <- numeric(length = K)
    valcount <- numeric(length = K)

    # first element is always added
    reservoir[1] <- data_stream[1]
    reservoir_position[1] <- 1 
    valcount[1] <- 1

    for (i in 2:N) {
  
        #proba <- (N - i) / N
# first, we fill up the reservoir with K distinct elements 

        if ((0 %in% reservoir)) {
            if (!(data_stream[i] %in% reservoir)) {
        # this is an element the reservoir presently does not have, add it

                zero_eles <- which(reservoir == 0)

        # choose first position

                ze <- zero_eles[1]
            
                reservoir[ze] <- data_stream[i]
                reservoir_position[ze] <- i
                valcount[ze] <- 1
        } else {
        # reservoir has this element, simply update its position value
                ele_pos <- which(reservoir == data_stream[i])
                reservoir_position[ele_pos] <- i # updated position 
                valcount[ele_pos] <- valcount[ele_pos] + 1 # add 1 to the count of that element
        }
        } else {
        # we have K elements in the reservoir 

            if (!(data_stream[i] %in% reservoir)) {
                # decrement all element counts by 1 and toss out all elements with a valcount of 0

                valcount <- valcount - 1

                zero_eles_valcount <- which(valcount == 0)

                if (length(zero_eles_valcount) > 0) {
                # set all these elements to zero
                    reservoir[zero_eles_valcount] <- 0
                
                # for this new element, find the first place where valcount = 0 and add
                
                #    zero_eles <- which(reservoir == 0)
                
                # choose first position
                
                #    ze <- zero_eles[1]
                
                #    reservoir[ze] <- data_stream[i]
                #    reservoir_position[ze] <- i
                #    valcount[ze] <- 1
                }# check if the value decrement results in any 0s, if not nothing else to be done
                
            } else {
        # the reservoir is full and element exists, simply update its position
                ele_pos <- which(reservoir == data_stream[i])
                reservoir_position[ele_pos] <- i # updated position 
                valcount[ele_pos] <- valcount[ele_pos] + 1 # add 1 to the count of that element
            }
        }
    
      if (i %% 10000 == 0) {
        cat("reservoir : ", reservoir, "\n")
        cat("valcount : ", valcount, "\n")
      }
    } # loop over stream of elements
  
    final_list <- list(reservoir = reservoir, reservoir_position = reservoir_position,
                       valcount = valcount)
      
}

# Main code !

set_data_params()

data_stream <- gen_data_stream(N)

data_stream_t_counts <- gen_data_stream_counts(data_stream)

data_stream_t_counts %>%
  ggplot(aes(x = val, y = n)) + geom_point()

# this is done here explicitly but in the real world setting, imagine no adversary and a random order of elements presented to the algo basically..

data_stream <- sample(data_stream, N, replace = F)

heavy_hitters <- compute_heavy_hitters(data_stream, N, K)

reservoir <- heavy_hitters$reservoir
reservoir_position <- heavy_hitters$reservoir_position
valcount <- heavy_hitters$valcount

# output
cat("Top ", K, "heavy hitters are : ", reservoir, "\n")

# A test
# Run this 10 times





